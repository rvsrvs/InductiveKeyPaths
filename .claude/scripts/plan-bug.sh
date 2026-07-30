#!/opt/homebrew/bin/bash
# plan-bug.sh — the WRITE path over git-bug for the plan-tracking CRDT DAG
# (Plan 2026-07-28-plans-as-a-git-bug-backed-crdt-dag, Phase 2).
#
# A plan is a git-bug bug carrying `kind:plan`; each phase (a DAG node) is a
# comment whose write-once header encodes `node`/`deps`; per-node status is a
# `phase/<slug>:<state>` label (Decision Log D3/D4). This script provides the
# four mutating operations over that model and nothing else:
#
#   new          — create a plan-bug (kind:plan, slug:, type:, release:)
#   phase-add    — add a phase-node comment + its phase/<slug>:not-started label
#   phase-status — flip a phase's status label (pure label op, per-phase)
#   land         — compute + tag the release, stamp landed:, close the bug
#
# All four are deterministic mechanism (the Repeatable-process principle): the
# label/header grammar is delegated to plan-labels.sh, and version computation
# to next-version.sh / tag-release.sh — this script owns only the git-bug
# orchestration, never a second copy of a grammar or the versioning rule.
#
# Concurrency (Risk-2, D5): each git-bug-touching operation runs under one
# exclusive `flock` on a repo-common lockfile (`with_store_lock`), so at most one
# plan-bug mutation touches the git-bug store at a time. This is required, not
# merely defensive: git-bug 0.10.1's READ path (`git bug bug show`) BLOCKS under
# concurrent store access rather than failing fast, so two un-serialized flips
# deadlock (~13% measured) inside a read that never returns — a bounded retry
# cannot rescue a call that never comes back. Serializing makes each flip atomic
# (no lost update, no partial read-modify-write) and sidesteps the deadlock; the
# flock releases automatically when the process exits, so a killed holder can
# never strand it. Writes additionally pass through `with_gitbug_lock` as
# defense-in-depth against a git-bug process OUTSIDE this script (e.g. the
# lefthook ref-sync) contending for the same store.
#
# The lock is scoped to store access ONLY, never held across slow work or arg
# validation. Every subcommand validates its args (and any pure grammar) lock-free
# and then grabs the flock itself around just its store-touching tail (_new_write
# / _phase_add_write / _phase_status_write / _land_finish). Two consequences: a
# malformed call (e.g. `new` with no --slug) fails fast and NEVER grabs the shared
# flock — so it cannot queue behind, or extend, a lock hold; and `land` does its
# network tag-push (tag-release.sh: fetch + push, retried — git refs and the
# remote, not the store) OUTSIDE the lock, taking it only for the two closing
# git-bug writes. The rule is: validate, grab the flock, perform the pre-planned
# store writes, release — never bracket validation or a network round trip, or one
# worktree would stall every other worktree's plan-bug ops.
#
# Encoding uses labels + comments + status only — no git-bug metadata-set (D4).
#
# Usage
# -----
#   plan-bug.sh new --slug <YYYY-MM-DD-kebab> --title <t> \
#                   [--type swift-macro|tooling] --release <major|minor|patch> \
#                   [--body-file <md> | --body <text>]
#       → creates the plan-bug; prints its full git-bug id to stdout.
#
#   plan-bug.sh phase-add --plan <id> --node <phase-slug> [--deps a,b] \
#                         (--body-file <md> | --body <text>)
#       → adds the phase-node comment (header validated via plan-labels.sh) and
#         stamps phase/<phase-slug>:not-started. Idempotent per (plan,node): a
#         re-run that finds the node already present is a no-op on the comment.
#
#   plan-bug.sh phase-status --plan <id> --node <phase-slug> --state <state>
#       → sets phase/<node>:<state>, removing any prior phase/<node>:* label.
#         Idempotent: setting the already-current state is a no-op.
#
#   plan-bug.sh land --plan <id> [--max-retries N]
#       → reads the plan-bug's release: label, computes the version via
#         next-version.sh, tags HEAD via tag-release.sh with a plan:<bug-id>
#         trailer, stamps landed:<X.Y.Z> on the bug, and closes it.
#         NOTE: the actual `git tag` runs wherever this is invoked; the plan
#         wires the call onto the master-merge path (Phase 5), never a worktree
#         branch — this script performs only the mechanism.
#
# Exit: 0 on success; 1 on bad arguments or a failed git-bug / version step.

set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly LABELS="$DIR/plan-labels.sh"
# Land-time versioning lives with gh-pr-merge (reused, not re-implemented).
readonly TAG_RELEASE="$DIR/../skills/gh-pr-merge/scripts/tag-release.sh"

die() {
    echo "Error: $1" >&2
    exit 1
}

# The store lock (with_store_lock) and the write-retry wrapper (with_gitbug_lock)
# plus their GITBUG_LOCK_* knobs now live in ONE shared, sourceable definition so
# every git-bug access — write path here, and the read scripts — serializes on the
# same lock (Plan 2026-07-29-plan-dag-hardening-self-triage, Phase 1, D1). Sourced
# AFTER die so the helper keeps this script's own die.
# shellcheck source-path=SCRIPTDIR source=lib/gitbug-store-lock.sh
# shellcheck disable=SC1091  # sourced helper is followed under -x; plain gate cannot open it
source "$DIR/lib/gitbug-store-lock.sh"

# require_body <body-file> <body-text> — echo a message body to stdout from
# whichever of the two forms was supplied (exactly one). Dies if both or neither.
require_body() {
    local file="$1" text="$2"
    if [[ -n "$file" ]]; then
        [[ -z "$text" ]] || die "give only one of --body-file / --body"
        [[ -f "$file" ]] || die "--body-file '$file' not found"
        cat "$file"
    elif [[ -n "$text" ]]; then
        printf '%s' "$text"
    else
        die "one of --body-file / --body is required"
    fi
}

# --- new --------------------------------------------------------------------
cmd_new() {
    local slug="" title="" type="swift-macro" release="" body_file="" body=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --slug) slug="${2:-}" && shift 2 ;;
            --title) title="${2:-}" && shift 2 ;;
            --type) type="${2:-}" && shift 2 ;;
            --release) release="${2:-}" && shift 2 ;;
            --body-file) body_file="${2:-}" && shift 2 ;;
            --body) body="${2:-}" && shift 2 ;;
            *) die "new: unknown argument '$1'" ;;
        esac
    done
    [[ -n "$slug" ]] || die "new: --slug is required"
    [[ -n "$title" ]] || die "new: --title is required"
    [[ -n "$release" ]] || die "new: --release is required"

    # Validate every label part up front (via the grammar single-source) so a
    # bad part fails before any git-bug write, keeping create atomic.
    local slug_label type_label release_label kind_label
    kind_label="$(bash "$LABELS" emit kind plan)" || die "new: bad kind"
    slug_label="$(bash "$LABELS" emit slug "$slug")" || die "new: bad --slug"
    type_label="$(bash "$LABELS" emit type "$type")" || die "new: bad --type"
    release_label="$(bash "$LABELS" emit release "$release")" || die "new: bad --release"

    local msg
    msg="$(require_body "$body_file" "$body" 2>/dev/null || printf '%s' "$title")"

    # All arg + grammar validation above is lock-free — a malformed `new` fails
    # fast without ever touching the store lock. Only the store writes below run
    # under the lock (see _new_write).
    with_store_lock _new_write "$title" "$msg" \
        "$kind_label" "$slug_label" "$type_label" "$release_label"
}

# _new_write <title> <msg> <label...> — the store-touching tail of new, run under
# the store lock: create the bug, then stamp its discriminator labels.
_new_write() {
    local title="$1" msg="$2"
    shift 2
    # Create, then stamp the discriminator labels. The id is the first whitespace
    # token of the `<id> created` line.
    local id
    id="$(git bug bug new --non-interactive -t "$title" -m "$msg" | head -n1 | awk '{print $1}')"
    [[ -n "$id" ]] || die "new: git-bug did not return a bug id"
    with_gitbug_lock git bug bug label new "$id" "$@" || die "new: labelling failed"
    printf '%s\n' "$id"
}

# node_status_label <plan-id> <node-slug> — echo the bug's current
# phase/<node>:* label, or nothing if the node has no status label yet.
node_status_label() {
    local id="$1" node="$2"
    git bug bug show "$id" --format json |
        jq -r --arg p "phase/$node:" '.labels[]? | select(startswith($p))' |
        head -n1
}

# node_present <plan-id> <node-slug> — 0 if a comment for <node-slug> already
# exists on the plan-bug (its header parses to that node), else 1.
node_present() {
    local id="$1" node="$2" body
    while IFS= read -r body; do
        [[ -n "$body" ]] || continue
        # Only the FIRST line of a comment is a header; parse-header ignores the
        # rest and rejects a non-header comment (the plan overview) with exit 1.
        if [[ "$(bash "$LABELS" parse-header --node "$body" 2>/dev/null)" == "$node" ]]; then
            return 0
        fi
    done < <(git bug bug show "$id" --format json | jq -r '.comments[]?.message')
    return 1
}

# --- phase-add --------------------------------------------------------------
cmd_phase_add() {
    local id="" node="" deps="" body_file="" body=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --plan) id="${2:-}" && shift 2 ;;
            --node) node="${2:-}" && shift 2 ;;
            --deps) deps="${2:-}" && shift 2 ;;
            --body-file) body_file="${2:-}" && shift 2 ;;
            --body) body="${2:-}" && shift 2 ;;
            *) die "phase-add: unknown argument '$1'" ;;
        esac
    done
    [[ -n "$id" ]] || die "phase-add: --plan is required"
    [[ -n "$node" ]] || die "phase-add: --node is required"

    local header
    header="$(bash "$LABELS" header "$node" "$deps")" || die "phase-add: bad node/deps grammar"

    # Arg + header-grammar validation above is lock-free — a malformed phase-add
    # fails fast without the store lock. The store-touching tail runs under the
    # lock (see _phase_add_write); the idempotency read and the write share one
    # lock hold so the check-then-write stays atomic.
    with_store_lock _phase_add_write "$id" "$node" "$header" "$body_file" "$body"
}

# _phase_add_write <plan-id> <node> <header> <body-file> <body> — the store tail
# of phase-add, run under the store lock. require_body is evaluated here (not in
# the caller) so an idempotent re-run that finds the node already present is a
# no-op even when it omits a body — the original semantics.
_phase_add_write() {
    local id="$1" node="$2" header="$3" body_file="$4" body="$5"

    # Idempotent per (plan,node): if the node's comment is already present, do
    # not add a duplicate — a re-run of a partially-applied phase-add is safe.
    if node_present "$id" "$node"; then
        return 0
    fi

    local phase_md comment
    phase_md="$(require_body "$body_file" "$body")"
    comment="$header"$'\n'"$phase_md"

    local tmp
    tmp="$(mktemp)"
    printf '%s' "$comment" >"$tmp"
    # Header must validate as a whole before it is written (write-once block).
    bash "$LABELS" validate-comment "$tmp" || {
        rm -f "$tmp"
        die "phase-add: assembled comment is not a well-formed node block"
    }
    with_gitbug_lock git bug bug comment new "$id" -F "$tmp" || {
        rm -f "$tmp"
        die "phase-add: adding the phase comment failed"
    }
    rm -f "$tmp"

    local status_label
    status_label="$(bash "$LABELS" emit phase "$node" not-started)"
    with_gitbug_lock git bug bug label new "$id" "$status_label" ||
        die "phase-add: stamping the initial status label failed"
}

# --- phase-status -----------------------------------------------------------
cmd_phase_status() {
    local id="" node="" state=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --plan) id="${2:-}" && shift 2 ;;
            --node) node="${2:-}" && shift 2 ;;
            --state) state="${2:-}" && shift 2 ;;
            *) die "phase-status: unknown argument '$1'" ;;
        esac
    done
    [[ -n "$id" ]] || die "phase-status: --plan is required"
    [[ -n "$node" ]] || die "phase-status: --node is required"
    [[ -n "$state" ]] || die "phase-status: --state is required"

    local new_label
    new_label="$(bash "$LABELS" emit phase "$node" "$state")" || die "phase-status: bad state"

    # Arg + state-grammar validation above is lock-free — a bad --state fails fast
    # without the store lock. The read-compare-flip below runs under one lock hold
    # (see _phase_status_write) so the check-then-write stays atomic.
    with_store_lock _phase_status_write "$id" "$node" "$new_label"
}

# _phase_status_write <plan-id> <node> <new-label> — the store tail of
# phase-status, run under the store lock: read the current status label and, if
# it differs, remove it and add the new one (exactly one label per node).
_phase_status_write() {
    local id="$1" node="$2" new_label="$3" current
    current="$(node_status_label "$id" "$node")"

    # Already at the target state → no-op (idempotent; a concurrent identical
    # flip is a safe repeat).
    [[ "$current" == "$new_label" ]] && return 0

    # Pure label op: remove the prior phase/<node>:* (if any), add the new one.
    # Removing first keeps exactly one status label per node at all times.
    if [[ -n "$current" ]]; then
        with_gitbug_lock git bug bug label rm "$id" "$current" ||
            die "phase-status: removing the prior status label failed"
    fi
    with_gitbug_lock git bug bug label new "$id" "$new_label" ||
        die "phase-status: adding the new status label failed"
}

# plan_release_kind <plan-id> — echo the plan-bug's declared release kind
# parsed from its release:<kind> label; exits 1 if none is present.
plan_release_kind() {
    local id="$1" kind
    kind="$(git bug bug show "$id" --format json |
        jq -r '.labels[]? | select(startswith("release:")) | sub("^release:"; "")' |
        head -n1)"
    [[ -n "$kind" ]] || return 1
    printf '%s\n' "$kind"
}

# --- land -------------------------------------------------------------------
cmd_land() {
    local id="" retries=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --plan) id="${2:-}" && shift 2 ;;
            --max-retries) retries="${2:-}" && shift 2 ;;
            *) die "land: unknown argument '$1'" ;;
        esac
    done
    [[ -n "$id" ]] || die "land: --plan is required"

    local release
    release="$(plan_release_kind "$id")" || die "land: plan-bug has no release: label"

    # Compute + tag + push via the reused land-time versioning driver. The tag
    # carries a plan:<bug-id> trailer (D7) — the id is the stable anchor, the
    # slug is decoration. tag-release.sh performs the collision-retry itself.
    #
    # This runs OUTSIDE the store lock (cmd_land is dispatched unwrapped in main):
    # it does only ref + remote work — a fetch, a tag, and a push that retries up
    # to N times over the network — and never touches the git-bug store, so it has
    # no bearing on the read-path deadlock the store lock guards against. Holding
    # the flock across these network round-trips is exactly the "lock held for long
    # periods" antipattern: it would stall phase-status/phase-add/new in every
    # other worktree of the clone for the whole push. The lock is taken only for
    # the two git-bug mutations that finish the land (_land_finish, below).
    local tag_args=(--bump "$release" --message "Release ($release) for plan $id" --plan-label "$id")
    [[ -n "$retries" ]] && tag_args+=(--max-retries "$retries")
    local tag_out
    tag_out="$(bash "$TAG_RELEASE" "${tag_args[@]}")" || die "land: tag-release.sh failed"
    # tag-release.sh prints TAGGED=X.Y.Z on success.
    local version="${tag_out#TAGGED=}"
    [[ "$tag_out" == TAGGED=* && -n "$version" ]] || die "land: could not read the tagged version"

    # Validate the computed version into a label BEFORE grabbing the lock — pure
    # grammar work, no store access — so the critical section is only the two
    # git-bug writes: stamp the plan→tag binding, then close the plan-bug.
    local landed_label
    landed_label="$(bash "$LABELS" emit landed "$version")" || die "land: bad computed version '$version'"
    with_store_lock _land_finish "$id" "$landed_label"
    printf 'LANDED=%s\n' "$version"
}

# _land_finish <plan-id> <landed-label> — the git-bug-touching tail of land, run
# under the store lock: stamp landed:<version> and close the bug. Kept a separate
# function so with_store_lock brackets exactly these two writes and nothing else.
_land_finish() {
    local id="$1" landed_label="$2"
    with_gitbug_lock git bug bug label new "$id" "$landed_label" || die "land: stamping landed: failed"
    with_gitbug_lock git bug bug status close "$id" || die "land: closing the plan-bug failed"
}

main() {
    local sub="${1:-}"
    shift || true
    # Every subcommand is dispatched UNWRAPPED: each parses and validates its args
    # (and any pure grammar) lock-free, then takes the store lock itself around
    # only its store-touching tail (_new_write / _phase_add_write /
    # _phase_status_write / _land_finish). So a malformed call fails fast without
    # ever grabbing the shared flock, and no lock is held across slow work (land's
    # network tag-push runs outside it). Usage/help take no lock — they never touch
    # the store (and must work outside a git repo).
    case "$sub" in
        new) cmd_new "$@" ;;
        phase-add) cmd_phase_add "$@" ;;
        phase-status) cmd_phase_status "$@" ;;
        land) cmd_land "$@" ;;
        "" | -h | --help)
            sed -n '2,60p' "$0" | sed 's/^# \{0,1\}//'
            exit 1
            ;;
        *)
            die "unknown subcommand '$sub' (expected: new|phase-add|phase-status|land)"
            ;;
    esac
}

# Run only when executed directly; a `source` (bats) leaves the functions
# callable without invoking main — so with_gitbug_lock is tested in-place.
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
