#!/usr/bin/env bash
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

# Re-exec under bash 5+ if PATH resolved an older bash (hooks/MCP can carry a stripped PATH).
if ((BASH_VERSINFO[0] < 5)); then
    # shellcheck disable=SC2016  # ${BASH_VERSINFO[0]} expands in the probed shell, not here.
    for _b in $(command -v -a bash 2>/dev/null) /opt/homebrew/bin/bash /usr/local/bin/bash; do
        [ -x "$_b" ] || continue
        _v=$("$_b" -c 'echo ${BASH_VERSINFO[0]}' 2>/dev/null) || continue
        [ "${_v:-0}" -ge 5 ] && exec "$_b" "$0" "$@"
    done
    echo "requires bash 5+ (found $BASH_VERSION; none on PATH or either Homebrew prefix)" >&2
    exit 78
fi
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIR="$SCRIPT_DIR"
declare -rx LABELS="$DIR/plan-labels.sh"
# Land-time versioning lives with gh-pr-merge, which is the `vcs` pack (reused, not
# re-implemented) — a cross-pack call, so it resolves by name (B10; F10, Rec E).
declare -rx TAG_RELEASE="$(harness exec --path tag-release.sh)"
# Reliable slug-existence source for cmd_import (see _reliable_existing_plan_id).
declare -rx ENUMERATE="$DIR/plan-bug-enumerate.sh"

# Per-close timeout (seconds) for the land-path close (write-deadlock workaround,
# git-bug 0.10.1, D1/R1). Overridable by env so a bats fixture can drive a fast,
# deterministic timeout. `:=` only assigns when unset, so a caller/test that pre-set
# it is respected.
: "${LAND_CLOSE_TIMEOUT:=120}"

# The store lock and snapshot live in shared libs (sourced after DIR is set).
# shellcheck disable=SC1091
source "${HARNESS_LIB_GITBUG_STORE_LOCK:=$(harness exec --path lib/gitbug-store-lock.sh)}"
export HARNESS_LIB_GITBUG_STORE_LOCK
# shellcheck disable=SC1091
source "${HARNESS_LIB_GITBUG_SNAPSHOT:=$(harness exec --path lib/gitbug-snapshot.sh)}"
export HARNESS_LIB_GITBUG_SNAPSHOT
# shellcheck source-path=SCRIPTDIR source=lib/plan-bug-lib.sh
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/plan-bug-lib.sh"
# shellcheck source-path=SCRIPTDIR source=lib/plan-bug-import-lib.sh
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/plan-bug-import-lib.sh"

main() {
    local sub="${1:-}"
    shift || true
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
            sed -n "2,70p" "$0" | sed "s/^# \{0,1\}//"
            exit 1
            ;;
        *)
            die "unknown subcommand '$sub' (expected: new|phase-add|phase-status|land|finish-land|import)"
            ;;
    esac
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
