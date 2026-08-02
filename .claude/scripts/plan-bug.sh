#!/opt/homebrew/bin/bash
# when: you must MUTATE plan/phase state in the git-bug CRDT DAG — create a plan-bug, add a
#   phase node, flip a phase's status label, or run the land op — rather than reading it
#   (plan-project.sh is the read path).
# usage: plan-bug.sh {new|phase-add|phase-status|land|finish-land|retire} [args…]
# approved: yes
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
#   finish-land  — stamp landed:<version> (if missing) + close the bug (no tag push)
#   retire       — strip slug: + kind:plan from a polluted plan-bug, stamp kind:bug
#                  + retired:<reason> so a fresh import can rebind the slug (D4)
#
# All six are deterministic mechanism (the Repeatable-process principle): the
# label/header grammar is delegated to plan-labels.sh, and version computation
# to next-version.sh / tag-release.sh — this script owns only the git-bug
# orchestration, never a second copy of a grammar or the versioning rule.
#
# Concurrency (Risk-2, D5): every plan-bug operation runs end-to-end under one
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
#   plan-bug.sh finish-land --plan <id> --version <X.Y.Z>
#       → the post-tag half of land (bug 60ad96f): stamps landed:<X.Y.Z> when the
#         plan-bug does not already carry a landed: label, then closes the bug via
#         the same timeout-guarded close_plan_bug path as `land`. Does NOT tag or
#         push — plan-tag-on-merge.sh already pushed the annotated tag. Idempotent:
#         already-landed + already-closed is a no-op success.
#
#   plan-bug.sh retire --slug <YYYY-MM-DD-kebab> [--reason <kebab>]
#       → finds the bug with slug:<slug>, removes slug: and kind:plan, adds
#         kind:bug and retired:<reason> (default dual-node-import-pollution).
#         Comments are immutable in git-bug — retire enables a clean re-import
#         under a new bug id. Prints RETIRED=<id>.
#
# Exit: 0 on success; 1 on bad arguments or a failed git-bug / version step.

set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly LABELS="$DIR/plan-labels.sh"
# Land-time versioning lives with gh-pr-merge (reused, not re-implemented).
readonly TAG_RELEASE="$DIR/../skills/gh-pr-merge/scripts/tag-release.sh"

# Per-close timeout (seconds) for the land-path close (write-deadlock workaround,
# git-bug 0.10.1, D1/R1). Overridable by env so a bats fixture can drive a fast,
# deterministic timeout. `:=` only assigns when unset, so a caller/test that pre-set
# it is respected.
: "${LAND_CLOSE_TIMEOUT:=120}"

die() {
    echo "Error: $1" >&2
    exit 1
}

# timeout_bin — the coreutils timeout binary (brew installs `timeout`; some hosts
# only have the g-prefixed `gtimeout`). Empty if neither is present; the close then
# runs unbounded (the idempotent-skip + retryable resume still hold, just without
# the wall-clock bound).
timeout_bin() {
    if command -v timeout >/dev/null 2>&1; then
        printf 'timeout'
    elif command -v gtimeout >/dev/null 2>&1; then
        printf 'gtimeout'
    fi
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
    kind_label="$(/opt/homebrew/bin/bash "$LABELS" emit kind plan)" || die "new: bad kind"
    slug_label="$(/opt/homebrew/bin/bash "$LABELS" emit slug "$slug")" || die "new: bad --slug"
    type_label="$(/opt/homebrew/bin/bash "$LABELS" emit type "$type")" || die "new: bad --type"
    release_label="$(/opt/homebrew/bin/bash "$LABELS" emit release "$release")" || die "new: bad --release"

    local msg
    msg="$(require_body "$body_file" "$body" 2>/dev/null || printf '%s' "$title")"

    # Create, then stamp the four discriminator labels. The id is the first
    # whitespace token of the `<id> created` line.
    local id
    id="$(git bug bug new --non-interactive -t "$title" -m "$msg" | head -n1 | awk '{print $1}')"
    [[ -n "$id" ]] || die "new: git-bug did not return a bug id"
    with_gitbug_lock git bug bug label new "$id" \
        "$kind_label" "$slug_label" "$type_label" "$release_label" || die "new: labelling failed"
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
        if [[ "$(/opt/homebrew/bin/bash "$LABELS" parse-header --node "$body" 2>/dev/null)" == "$node" ]]; then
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
    header="$(/opt/homebrew/bin/bash "$LABELS" header "$node" "$deps")" || die "phase-add: bad node/deps grammar"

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
    /opt/homebrew/bin/bash "$LABELS" validate-comment "$tmp" || {
        rm -f "$tmp"
        die "phase-add: assembled comment is not a well-formed node block"
    }
    with_gitbug_lock git bug bug comment new "$id" -F "$tmp" || {
        rm -f "$tmp"
        die "phase-add: adding the phase comment failed"
    }
    rm -f "$tmp"

    local status_label
    status_label="$(/opt/homebrew/bin/bash "$LABELS" emit phase "$node" not-started)"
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

    local new_label current
    new_label="$(/opt/homebrew/bin/bash "$LABELS" emit phase "$node" "$state")" || die "phase-status: bad state"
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

# close_plan_bug <plan-id> — idempotent, timeout-guarded close of a plan-bug (D1).
# Returns 0 if the bug ends up closed (already-closed is a no-op), non-zero if the
# close wedges past the timeout or fails. Called only from inside a with_store_lock
# scope (cmd_land), so it must NOT take the store lock again — it reads the current
# status with a plain `git bug bug show` and performs the single close write through
# with_gitbug_lock, bounded by timeout so a wedge (git-bug 0.10.1 write-deadlock)
# fails fast and retryably instead of hanging the land under the held lock.
close_plan_bug() {
    local id="$1" current tb rc
    current="$(git bug bug show "$id" --field status 2>/dev/null || true)"
    # Idempotent: already closed → nothing to do (safe retry of a partial land).
    [[ "$current" == closed ]] && return 0
    tb="$(timeout_bin)"
    rc=0
    if [[ -n "$tb" ]]; then
        # $1/$2 are the child /opt/homebrew/bin/bash -c's positionals (the lock lib + the id), expanded
        # by the child, not this shell — the single quotes are intentional.
        # shellcheck disable=SC2016
        "$tb" "$LAND_CLOSE_TIMEOUT" /opt/homebrew/bin/bash -c '
            set -euo pipefail
            source "$1"
            with_gitbug_lock git bug bug status close "$2"
        ' _ "$DIR/lib/gitbug-store-lock.sh" "$id" || rc=$?
    else
        with_gitbug_lock git bug bug status close "$id" || rc=$?
    fi
    return "$rc"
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
    local tag_args=(--bump "$release" --message "Release ($release) for plan $id" --plan-label "$id")
    [[ -n "$retries" ]] && tag_args+=(--max-retries "$retries")
    local tag_out
    tag_out="$(/opt/homebrew/bin/bash "$TAG_RELEASE" "${tag_args[@]}")" || die "land: tag-release.sh failed"
    # tag-release.sh prints TAGGED=X.Y.Z on success.
    local version="${tag_out#TAGGED=}"
    [[ "$tag_out" == TAGGED=* && -n "$version" ]] || die "land: could not read the tagged version"

    # Stamp the plan→tag binding as a label, then close the plan-bug.
    local landed_label
    landed_label="$(/opt/homebrew/bin/bash "$LABELS" emit landed "$version")" || die "land: bad computed version '$version'"
    with_gitbug_lock git bug bug label new "$id" "$landed_label" || die "land: stamping landed: failed"

    # Hardened close (D1/R1): idempotent + timeout-guarded so a future land actually
    # persists the close — a wedged `status close` (git-bug 0.10.1 write-deadlock)
    # must never leave the bug `landed:`-but-open. Already-closed → no-op (a retry of
    # a partially-applied land is safe). The close runs under the SAME store lock
    # cmd_land already holds (main: `land) with_store_lock cmd_land`), so it is NOT
    # re-wrapped (self-deadlock guard, D1) — the PR #75 rule (no validation/network
    # under the lock) is preserved: only this pre-planned write runs here.
    close_plan_bug "$id" || die "land: closing the plan-bug failed (a wedged close leaves landed:-but-open; re-run land to resume the close)"
    printf 'LANDED=%s\n' "$version"
}

# --- finish-land ------------------------------------------------------------
# Post-tag stamp+close for the bot land path (plan-tag-on-merge). Tag push is
# already done; this is the store-side half of land so landed: never re-accumulates
# as open (60ad96f).
cmd_finish_land() {
    local id="" version=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --plan) id="${2:-}" && shift 2 ;;
            --version) version="${2:-}" && shift 2 ;;
            *) die "finish-land: unknown argument '$1'" ;;
        esac
    done
    [[ -n "$id" ]] || die "finish-land: --plan is required"
    [[ -n "$version" ]] || die "finish-land: --version is required"
    [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] ||
        die "finish-land: --version must be X.Y.Z (got '$version')"

    # Assert kind:plan (never finish-land a real defect bug).
    git bug bug show "$id" --format json |
        jq -e 'any(.labels[]?; . == "kind:plan")' >/dev/null ||
        die "finish-land: bug $id is not a kind:plan bug"

    local existing
    existing="$(git bug bug show "$id" --format json |
        jq -r '[.labels[]? | select(startswith("landed:"))] | first // empty')"
    if [[ -z "$existing" ]]; then
        local landed_label
        landed_label="$(/opt/homebrew/bin/bash "$LABELS" emit landed "$version")" ||
            die "finish-land: bad version '$version'"
        with_gitbug_lock git bug bug label new "$id" "$landed_label" ||
            die "finish-land: stamping landed: failed"
    fi

    close_plan_bug "$id" ||
        die "finish-land: closing the plan-bug failed (re-run finish-land to resume the close)"
    printf 'PLAN_BUG_CLOSED=%s\n' "$id"
    if [[ -z "$existing" ]]; then
        printf 'LANDED=%s\n' "$version"
    else
        printf 'LANDED=%s\n' "${existing#landed:}"
    fi
}

# --- retire -----------------------------------------------------------------
# Strip slug: + kind:plan so a fresh plan-import can rebind the slug (immutable
# phase comments cannot be deleted in git-bug). Stamps kind:bug + retired:<reason>.
cmd_retire() {
    local slug="" reason="dual-node-import-pollution"
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --slug) slug="${2:-}" && shift 2 ;;
            --reason) reason="${2:-}" && shift 2 ;;
            *) die "retire: unknown argument '$1'" ;;
        esac
    done
    [[ -n "$slug" ]] || die "retire: --slug is required"
    [[ "$reason" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]] ||
        die "retire: --reason must be a kebab token (got '$reason')"

    local slug_label id
    slug_label="$(/opt/homebrew/bin/bash "$LABELS" emit slug "$slug")" ||
        die "retire: bad slug '$slug'"
    id="$(git bug bug --format json |
        jq -r --arg s "$slug_label" \
            'map(select(any(.labels[]?; . == $s))) | .[].id' | head -n1)"
    [[ -n "$id" ]] || die "retire: no bug with $slug_label"

    # Remove slug and kind:plan (idempotent if already gone).
    with_gitbug_lock git bug bug label rm "$id" "$slug_label" 2>/dev/null || true
    with_gitbug_lock git bug bug label rm "$id" "kind:plan" 2>/dev/null || true
    # Ensure kind:bug so the bug remains in the defect enumeration, not as a plan.
    if ! git bug bug show "$id" --format json |
        jq -e 'any(.labels[]?; . == "kind:bug")' >/dev/null 2>&1; then
        with_gitbug_lock git bug bug label new "$id" "kind:bug" ||
            die "retire: adding kind:bug failed"
    fi
    local retired_label="retired:${reason}"
    if ! git bug bug show "$id" --format json |
        jq -e --arg r "$retired_label" 'any(.labels[]?; . == $r)' >/dev/null 2>&1; then
        with_gitbug_lock git bug bug label new "$id" "$retired_label" ||
            die "retire: adding $retired_label failed"
    fi
    printf 'RETIRED=%s\n' "$id"
    printf 'SLUG=%s\n' "$slug"
    printf 'REASON=%s\n' "$reason"
}

main() {
    local sub="${1:-}"
    shift || true
    # Each mutating subcommand runs end-to-end under one store lock (see
    # with_store_lock): this serializes all git-bug access and is what makes the
    # read path safe under concurrency. Usage/help take no lock — they never
    # touch the store (and must work outside a git repo).
    case "$sub" in
        new) with_store_lock cmd_new "$@" ;;
        phase-add) with_store_lock cmd_phase_add "$@" ;;
        phase-status) with_store_lock cmd_phase_status "$@" ;;
        land) with_store_lock cmd_land "$@" ;;
        finish-land) with_store_lock cmd_finish_land "$@" ;;
        retire) with_store_lock cmd_retire "$@" ;;
        "" | -h | --help)
            sed -n '2,80p' "$0" | sed 's/^# \{0,1\}//'
            exit 1
            ;;
        *)
            die "unknown subcommand '$sub' (expected: new|phase-add|phase-status|land|finish-land|retire)"
            ;;
    esac
}

# Run only when executed directly; a `source` (bats) leaves the functions
# callable without invoking main — so with_gitbug_lock is tested in-place.
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
