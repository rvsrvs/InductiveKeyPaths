#!/opt/homebrew/bin/bash
# when: you must MUTATE plan/phase state in the git-bug CRDT DAG — create a plan-bug, add a
#   phase node, flip a phase's status label, batch-import a plan, or run the land op — rather
#   than reading it (plan-project.sh is the read path).
# usage: plan-bug.sh {new|phase-add|phase-status|land|finish-land|import} [args…]
# portability: any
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
#
# All five are deterministic mechanism (the Repeatable-process principle): the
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
#   plan-bug.sh import --slug <slug> --release <kind> --type <type> \
#                      --phases-file <path> [--dry-run]
#       → batches all CRDT ops for one plan (bug new + labels + N × (comment +
#         label)) under ONE with_gitbug_lock acquisition (Decision D2). Idempotent
#         per slug: prints the existing id and exits 0 if the slug is already in
#         the store. --dry-run prints all planned ops without executing. Phases-file
#         format: one line per phase, whitespace-separated: <node> <state> [<deps>
#         [<block-file>]]. <deps> is "-" when a following <block-file> is present
#         but the phase has no deps (position must stay stable once 4 fields are
#         used). <block-file> is a path to the phase's markdown content (bug
#         7b49bcc): when present, the phase's comment body is header + markdown,
#         matching phase-add's shape; when absent, the body is header-only.
#
# Exit: 0 on success; 1 on bad arguments or a failed git-bug / version step.

set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly LABELS="$DIR/plan-labels.sh"
# Land-time versioning lives with gh-pr-merge (reused, not re-implemented).
readonly TAG_RELEASE="$DIR/../skills/gh-pr-merge/scripts/tag-release.sh"
# Reliable slug-existence source for cmd_import (see _reliable_existing_plan_id).
readonly ENUMERATE="$DIR/plan-bug-enumerate.sh"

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

# Snapshot library — provides gitbug_snapshot_invalidate so every write below
# drops the session-level read cache, forcing the next reader to re-fetch.
# Reads inside this file (node_status_label, node_present, plan_release_kind) use
# direct git-bug calls — they run under a held lock where freshness is guaranteed.
# shellcheck source-path=SCRIPTDIR source=lib/gitbug-snapshot.sh
# shellcheck disable=SC1091
source "$DIR/lib/gitbug-snapshot.sh"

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

# _reliable_existing_plan_id <slug> — the id of an existing kind:plan bug
# carrying slug:<slug>, or empty if none. Uses plan-bug-enumerate.sh's direct
# ref/object scan rather than `git bug bug --format json` (the bulk listing):
# on this store git-bug 0.10.1's bulk/bleve-backed enumeration is documented as
# stale/incomplete (bug aaf8251 measured it surfacing only 3 of 135 bugs), and
# cmd_import's prior use of that call for its slug-existence check was the
# primary cause of duplicate plan-bugs for one slug (10 slugs affected in this
# store — see the duplicate-plan-bugs bugs filed 2026-08-12). Safe to call while
# already holding with_store_lock: enumerate.sh takes no lock of its own (pure
# git object reads), so there is no nested-flock deadlock risk.
_reliable_existing_plan_id() {
    local slug="$1"
    /opt/homebrew/bin/bash "$ENUMERATE" --kind plan --status all |
        awk -F'\t' -v s="slug:$slug" '
            {
                n = split($3, labels, ",")
                for (i = 1; i <= n; i++) if (labels[i] == s) { print $1; exit }
            }
        '
}

# --- import -----------------------------------------------------------------
# cmd_import — batch all CRDT ops for one plan (bug new + labels + N × (comment
# + label)) under ONE with_gitbug_lock acquisition, collapsing the prior ~11
# separate lock acquisitions per plan into a single CS (Decision D2).
#
# Concurrency (fixed 2026-08-12): import now runs under the SAME outer
# with_store_lock as new/phase-add/phase-status/finish-land (dispatch below) —
# previously it deliberately skipped the outer lock ("manages its own single
# with_gitbug_lock internally"), which is a retry-on-error wrapper, not a
# mutex. Combined with the stale existence check above, two cmd_import calls
# for the same not-yet-imported slug could both pass the check and both
# create a plan-bug. The outer lock now makes the existence check and the
# creation one atomic critical section, closing that window.
#
# Phases-file format: one line per phase, whitespace-separated fields:
#   <node-slug> <state> [<deps>]
# where deps is omitted for a root (first) phase.
# Example:
#   phase-0 complete
#   phase-1 not-started phase-0
#
# Usage:
#   plan-bug.sh import --slug <slug> --release <kind> --type <type> \
#                      --phases-file <path> [--dry-run]
cmd_import() {
    local slug="" title="" release="" type="swift-macro" phases_file="" body_file="" dry_run=false
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --slug) slug="${2:-}" && shift 2 ;;
            --title) title="${2:-}" && shift 2 ;;
            --release) release="${2:-}" && shift 2 ;;
            --type) type="${2:-}" && shift 2 ;;
            --phases-file) phases_file="${2:-}" && shift 2 ;;
            --body-file) body_file="${2:-}" && shift 2 ;;
            --dry-run) dry_run=true && shift ;;
            *) die "import: unknown argument '$1'" ;;
        esac
    done
    [[ -n "$slug" ]] || die "import: --slug is required"
    [[ -n "$release" ]] || die "import: --release is required"
    [[ -n "$phases_file" ]] || die "import: --phases-file is required"
    [[ -f "$phases_file" ]] || die "import: --phases-file '$phases_file' not found"
    [[ -z "$body_file" || -f "$body_file" ]] || die "import: --body-file '$body_file' not found"
    # Default title to slug when not supplied (maintains backward compat with bats fixtures).
    [[ -n "$title" ]] || title="$slug"

    # Validate plan-level labels up front so a bad argument fails before any
    # store write (keeps create atomic: all-or-nothing).
    local kind_label slug_label type_label release_label
    kind_label="$(/opt/homebrew/bin/bash "$LABELS" emit kind plan)" || die "import: bad kind"
    slug_label="$(/opt/homebrew/bin/bash "$LABELS" emit slug "$slug")" || die "import: bad --slug"
    type_label="$(/opt/homebrew/bin/bash "$LABELS" emit type "$type")" || die "import: bad --type"
    release_label="$(/opt/homebrew/bin/bash "$LABELS" emit release "$release")" || die "import: bad --release"

    # Idempotency check: if a bug with slug:<slug> already exists, print its id
    # and return 0. cmd_import now runs entirely under the dispatch's outer
    # with_store_lock (see the "Concurrency (fixed 2026-08-12)" note above), so
    # this check and the creation below are one atomic critical section.
    local existing_id
    existing_id="$(_reliable_existing_plan_id "$slug")"

    # --dry-run: print all planned ops to stdout without executing.
    if [[ "$dry_run" == true ]]; then
        printf 'DRY-RUN: import --slug %s --release %s --type %s\n' "$slug" "$release" "$type"
        if [[ -n "$existing_id" ]]; then
            printf 'SKIP (already imported: %s)\n' "$existing_id"
            return 0
        fi
        printf 'OP: git bug bug new --non-interactive -t %s -m "Imported plan: %s"\n' "$title" "$slug"
        printf 'OP: git bug bug label new <id> %s %s %s %s\n' \
            "$kind_label" "$slug_label" "$type_label" "$release_label"
        while IFS= read -r line; do
            [[ -n "$line" ]] || continue
            local p_node p_state p_deps p_blockfile p_label p_header
            p_node="$(printf '%s' "$line" | awk '{print $1}')"
            p_state="$(printf '%s' "$line" | awk '{print $2}')"
            p_deps="$(printf '%s' "$line" | awk '{print $3}')"
            [[ "$p_deps" == "-" ]] && p_deps=""
            p_blockfile="$(printf '%s' "$line" | awk '{print $4}')"
            p_label="$(/opt/homebrew/bin/bash "$LABELS" emit phase "$p_node" "$p_state")" ||
                die "import: bad phase state '$p_state' for node '$p_node'"
            p_header="$(/opt/homebrew/bin/bash "$LABELS" header "$p_node" "$p_deps")" ||
                die "import: bad node/deps grammar for node '$p_node'"
            if [[ -n "$p_blockfile" && -f "$p_blockfile" ]]; then
                printf 'OP: git bug bug comment new <id> -m <phase-%s-body: header + phase markdown>\n' "$p_node"
            else
                printf 'OP: git bug bug comment new <id> -m "%s"\n' "$p_header"
            fi
            printf 'OP: git bug bug label new <id> %s\n' "$p_label"
        done <"$phases_file"
        return 0
    fi

    # Already imported → idempotent return.
    if [[ -n "$existing_id" ]]; then
        printf '%s\n' "$existing_id"
        return 0
    fi

    # Pre-lock preparation: parse all phase records and validate labels, write
    # per-phase comment files (body) and label files so file I/O never runs
    # inside the critical section.
    local tmp_dir
    tmp_dir="$(mktemp -d)"
    # shellcheck disable=SC2064  # variables intentionally expanded now to capture current values
    trap "rm -rf '$tmp_dir'" EXIT
    local phase_count=0

    while IFS= read -r line; do
        [[ -n "$line" ]] || continue
        local p_node p_state p_deps p_blockfile p_label p_header
        p_node="$(printf '%s' "$line" | awk '{print $1}')"
        p_state="$(printf '%s' "$line" | awk '{print $2}')"
        p_deps="$(printf '%s' "$line" | awk '{print $3}')"
        [[ "$p_deps" == "-" ]] && p_deps=""
        p_blockfile="$(printf '%s' "$line" | awk '{print $4}')"
        # Validate both label and header grammar before the lock.
        p_label="$(/opt/homebrew/bin/bash "$LABELS" emit phase "$p_node" "$p_state")" || {
            rm -rf "$tmp_dir"
            die "import: bad phase state '$p_state' for node '$p_node'"
        }
        p_header="$(/opt/homebrew/bin/bash "$LABELS" header "$p_node" "$p_deps")" || {
            rm -rf "$tmp_dir"
            die "import: bad node/deps grammar for node '$p_node'"
        }
        # Write body file (comment content) and label file for this phase. When
        # the caller supplied a phase-markdown block file (plan-import.sh's
        # import_one, which already computes it for checklist_state — see bug
        # 7b49bcc), concatenate header + phase markdown, matching cmd_phase_add's
        # comment shape. Without one (e.g. a caller that has no source markdown),
        # fall back to the header-only body — the pre-fix behavior.
        if [[ -n "$p_blockfile" && -f "$p_blockfile" ]]; then
            {
                printf '%s\n' "$p_header"
                cat "$p_blockfile"
            } >"$tmp_dir/phase-${phase_count}.txt"
        else
            printf '%s\n' "$p_header" >"$tmp_dir/phase-${phase_count}.txt"
        fi
        printf '%s\n' "$p_label" >"$tmp_dir/phase-${phase_count}-label.txt"
        phase_count=$((phase_count + 1))
    done <"$phases_file"

    # Single lock acquisition: bug new + plan labels + all phase ops.
    # The id is communicated out via a temp file because with_gitbug_lock
    # discards stdout (captures it as /dev/null for the retry loop).
    local id_file
    id_file="$tmp_dir/new-id.txt"
    with_gitbug_lock _cmd_import_body \
        "$slug" "$title" "$kind_label" "$slug_label" "$type_label" "$release_label" \
        "$tmp_dir" "$phase_count" "$id_file" "${body_file:-}" || {
        rm -rf "$tmp_dir"
        die "import: batch import under lock failed"
    }

    local new_id
    new_id="$(cat "$id_file" 2>/dev/null || true)"
    rm -rf "$tmp_dir"
    [[ -n "$new_id" ]] || die "import: batch import did not return a bug id"
    printf '%s\n' "$new_id"
}

# _cmd_import_body <slug> <title> <kind_label> <slug_label> <type_label> <release_label>
#                  <tmp_dir> <phase_count> <id_file> [<body_file>]
# Runs INSIDE with_gitbug_lock — all git-bug mutations for one plan in one CS.
# Phase body files:  <tmp_dir>/phase-N.txt
# Phase label files: <tmp_dir>/phase-N-label.txt
# (Both written by cmd_import before the lock; pure file reads inside the lock.)
# The new bug id is written to <id_file> (caller reads it after lock release,
# since with_gitbug_lock discards this function's stdout).
# Optional <body_file>: when non-empty, used as the create-message body instead
# of the fallback "Imported plan: <slug>" so callers can pass plan preamble content.
_cmd_import_body() {
    local slug="$1" title="$2" kind_label="$3" slug_label="$4" type_label="$5" release_label="$6"
    local tmp_dir="$7" phase_count="$8" id_file="$9" body_file="${10:-}"

    # Build the create-message: use body_file content when provided; otherwise
    # fall back to a minimal import provenance message.
    # Note: git bug bug new --non-interactive with -F sets the title, not the body;
    # body must be passed via -m.
    local short_id id create_msg
    if [[ -n "$body_file" && -f "$body_file" ]]; then
        create_msg="$(cat "$body_file")"
    else
        create_msg="Imported plan: $slug"
    fi
    short_id="$(git bug bug new --non-interactive -t "$title" -m "$create_msg" |
        head -n1 | awk '{print $1}')"
    [[ -n "$short_id" ]] || return 1
    id="$(git bug bug show "$short_id" --format json | jq -r '.id')"
    [[ -n "$id" ]] || return 1

    # Write full id to file for caller to read after lock release.
    printf '%s\n' "$id" >"$id_file"

    # Stamp the four discriminator labels.
    git bug bug label new "$id" \
        "$kind_label" "$slug_label" "$type_label" "$release_label" || return 1

    # Add each phase: comment body + status label.
    local i
    for ((i = 0; i < phase_count; i++)); do
        local body_file label_file p_label
        body_file="$tmp_dir/phase-${i}.txt"
        label_file="$tmp_dir/phase-${i}-label.txt"
        [[ -f "$body_file" && -f "$label_file" ]] || return 1
        # -m (not -F): git-bug's -F reader strips any line starting with '#'
        # (git's comment-char convention), silently destroying markdown
        # headings ('## Phase N', '### Checklist') in the phase body.
        git bug bug comment new "$id" -m "$(cat "$body_file")" || return 1
        p_label="$(cat "$label_file")"
        git bug bug label new "$id" "$p_label" || return 1
    done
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
    # -m (not -F): git-bug's -F reader strips any line starting with '#'
    # (git's comment-char convention), silently destroying markdown headings
    # ('## Phase N', '### Checklist') in the phase body. $tmp is still needed
    # above for validate-comment, which reads a file path.
    with_gitbug_lock git bug bug comment new "$id" -m "$comment" || {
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
# Store half of land: stamp landed: + close. Runs under with_store_lock only
# (tag/network already finished outside the flock).
_land_store_side() {
    local id="$1" version="$2" landed_label
    landed_label="$(/opt/homebrew/bin/bash "$LABELS" emit landed "$version")" || die "land: bad computed version '$version'"
    with_gitbug_lock git bug bug label new "$id" "$landed_label" || die "land: stamping landed: failed"
    # Hardened close under the held outer lock (no re-entry of with_store_lock).
    close_plan_bug "$id" || die "land: closing the plan-bug failed (a wedged close leaves landed:-but-open; re-run land to resume the close)"
}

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

    # Short locked read for release kind only — not the whole tag pipeline.
    local release
    release="$(with_store_lock plan_release_kind "$id")" || die "land: plan-bug has no release: label"

    # Compute + tag + push OUTSIDE the store flock (network / git tag must not hold CS).
    local tag_args=(--bump "$release" --message "Release ($release) for plan $id" --plan-label "$id")
    [[ -n "$retries" ]] && tag_args+=(--max-retries "$retries")
    local tag_out
    tag_out="$(/opt/homebrew/bin/bash "$TAG_RELEASE" "${tag_args[@]}")" || die "land: tag-release.sh failed"
    local version="${tag_out#TAGGED=}"
    [[ "$tag_out" == TAGGED=* && -n "$version" ]] || die "land: could not read the tagged version"

    with_store_lock _land_store_side "$id" "$version"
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

main() {
    local sub="${1:-}"
    shift || true
    # ── Public subcommand dispatch ───────────────────────────────────────────
    # PUBLIC subcommands (callable by external scripts and agents):
    #   new          → cmd_new          (create a plan-bug)
    #   phase-add    → cmd_phase_add    (add a phase-node comment + status label)
    #   phase-status → cmd_phase_status (flip a phase's status label)
    #   land         → cmd_land         (tag release, stamp landed:, close bug)
    #   finish-land  → cmd_finish_land  (stamp landed: + close, no tag push)
    #   import       → cmd_import       (batch-import one plan under one lock)
    #
    # PRIVATE helpers (used internally only, not valid subcommands):
    #   _cmd_import_body   (lock-protected body of cmd_import)
    #   close_plan_bug     (timeout-guarded close, called by land/finish-land)
    #   with_gitbug_lock   (lock/retry wrapper, called by each cmd)
    #   with_store_lock    (outer flock serializer, called by dispatch below)
    #   gitbug_snapshot_invalidate  (cache invalidation after any write)
    # ────────────────────────────────────────────────────────────────────────
    # new / phase-add / phase-status / finish-land / import: multi-CLI RMW under
    # one outer with_store_lock (atomic-multi, D5). land manages its own short
    # locks so tag-release (network) never runs under the flock. import was
    # previously exempted from the outer lock ("manages its own single
    # with_gitbug_lock internally") — that gap let its slug-existence check and
    # its creation run as two separate, unsynchronized steps, which produced
    # duplicate plan-bugs under concurrent import calls for the same slug (fixed
    # 2026-08-12; see _reliable_existing_plan_id above).
    case "$sub" in
        new)
            with_store_lock cmd_new "$@"
            gitbug_snapshot_invalidate
            ;;
        phase-add)
            with_store_lock cmd_phase_add "$@"
            gitbug_snapshot_invalidate
            ;;
        phase-status)
            with_store_lock cmd_phase_status "$@"
            gitbug_snapshot_invalidate
            ;;
        land)
            cmd_land "$@"
            gitbug_snapshot_invalidate
            ;;
        finish-land)
            with_store_lock cmd_finish_land "$@"
            gitbug_snapshot_invalidate
            ;;
        import)
            with_store_lock cmd_import "$@"
            gitbug_snapshot_invalidate
            ;;
        "" | -h | --help)
            sed -n '2,70p' "$0" | sed 's/^# \{0,1\}//'
            exit 1
            ;;
        *)
            die "unknown subcommand '$sub' (expected: new|phase-add|phase-status|land|finish-land|import)"
            ;;
    esac
}

# Run only when executed directly; a `source` (bats) leaves the functions
# callable without invoking main — so with_gitbug_lock is tested in-place.
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
