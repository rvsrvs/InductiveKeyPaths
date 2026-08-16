#!/usr/bin/env bash
# when: you discover landed-but-open plan bugs in the git-bug store and need a one-shot
#   backfill to close every kind:plan bug carrying a landed: label.
# usage: plan-bug-backfill-close.sh [--dry-run] [--timeout <secs>] | --one <id>
# portability: any
# approved: yes
# plan-bug-backfill-close.sh — close every landed-but-open plan-bug so the store
# stops reporting finished plans as open (Plan
# 2026-07-30-plan-tracking-store-health-and-shell-safety-hardening, Phase 1;
# bug 8001ee5, Decision Log D1).
#
# The `landed:<X.Y.Z>` labels on the historical plans were back-stamped by the
# import/retrofit path (plan-import.sh stamps kind:plan + landed: but never sets
# status; plan-cutover.sh imports at land with all phases already complete), and
# nothing ever closed them: of the kind:plan bugs, every one carrying landed:
# remained `open`. Every "what's outstanding" query is therefore wrong. This
# one-shot back-fill closes each such bug. Paired with the hardened cmd_land
# close (plan-bug.sh), it makes `landed ⇒ closed` an invariant (asserted by
# plan-bug-verify.sh).
#
# Enumeration goes through the shared plan-bug-enumerate.sh (`--kind plan`), the
# reliable kind-scoped ref-based listing (Phase 2, D3/D6) — NOT `git bug ls`, whose
# bleve index is stale/incomplete on git-bug 0.10.1 (surfaces only 3 of 135 bugs;
# bug aaf8251). enumerate reads each bug under the shared store lock and emits a
# stable `id\tstatus\tlabels\ttitle` TSV; this script keeps only the landed-AND-open
# rows as its resume-safe work-list.
#
# Deadlock-safety (git-bug 0.10.1, D1/R1): the store's write path can wedge under
# contention. This script is therefore
#   - IDEMPOTENT: an already-closed bug is a SKIP; a re-run does no work.
#   - CHUNKED:    exactly one `git bug bug status close` per process invocation is
#                 possible via --one; the default loop still closes each bug in a
#                 separate, timeout-guarded child so no single close blocks the run.
#   - TIMEOUT-GUARDED + RESUMABLE: each close runs under coreutils timeout; a wedged
#                 close exits 124, is named, and STOPs — a re-run resumes because the
#                 already-closed bugs are skipped and only the wedged one is retried.
#
# Every store read/write serializes on the shared store lock (with_store_lock),
# honoring the PR #75 rule: validate first, take the lock, do the pre-planned
# write, release — never bracket validation or a slow scan under the lock.
#
# Usage
# -----
#   plan-bug-backfill-close.sh [--dry-run] [--timeout <secs>]
#       → close every open kind:plan bug carrying a landed: label. Prints
#         `CLOSED=<id>` / `SKIP=<id>` per bug and a summary. --dry-run reports
#         what WOULD close without writing.
#
#   plan-bug-backfill-close.sh --one <id> [--timeout <secs>]
#       → close exactly ONE bug (the chunk-per-process form for a wedged retry).
#
# Exit: 0 on success; 1 on bad arguments or git-bug absence; 124 (propagated) when
# a close wedges past the timeout (re-run to resume).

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
readonly ENUMERATE="$DIR/plan-bug-enumerate.sh"

# Per-close timeout (seconds) for the write-deadlock workaround. Overridable by env
# or --timeout so a bats fixture can drive a fast, deterministic timeout. `:=` only
# assigns when unset, so a caller/test that pre-set it is respected.
: "${BACKFILL_CLOSE_TIMEOUT:=120}"

die() {
    echo "Error: $1" >&2
    exit 1
}

# Sourced AFTER die so the helper keeps this script's own die. Provides
# with_store_lock / with_gitbug_lock for the store reads and the close write.
# shellcheck disable=SC1091  # sourced helper is followed under -x; plain gate cannot open it
source "${HARNESS_LIB_GITBUG_STORE_LOCK:=$(harness exec --path lib/gitbug-store-lock.sh)}"
export HARNESS_LIB_GITBUG_STORE_LOCK

# gitbug_available — true iff a git-bug the scripts can drive is present. The
# back-fill cannot close bugs in a store it cannot reach; absence is a hard error.
gitbug_available() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# timeout_bin — the coreutils timeout binary (brew installs `timeout`; some hosts
# only have the g-prefixed `gtimeout`). Empty if neither is present; the close then
# runs unbounded (chunk-per-process + resume still hold, just without the bound).
timeout_bin() {
    if command -v timeout >/dev/null 2>&1; then
        printf 'timeout'
    elif command -v gtimeout >/dev/null 2>&1; then
        printf 'gtimeout'
    fi
}

# _read_bug_json <id> — the bug's `git bug bug show --format json`, or empty on a
# read failure. Direct git-bug read; only ever called through with_store_lock (D1).
# Still used by cmd_one's per-id status pre-check (a single bug, not the work-list).
_read_bug_json() {
    git bug bug show "$1" --format json 2>/dev/null || true
}

# landed_open_plan_ids — print, one per line, the id of every kind:plan bug that
# is `open` AND carries a landed: label. Enumeration is delegated to the shared
# plan-bug-enumerate.sh (`--kind plan`) — the reliable kind-scoped ref-based
# listing (Phase 2, D3/D6); this function keeps only the open, landed: rows from
# its `id\tstatus\tlabels\ttitle` TSV. Because an already-closed bug is filtered
# out here, this is the resume-safe work-list: a re-run naturally continues from a
# wedge (the closed bugs never reappear).
landed_open_plan_ids() {
    local id status labels rest
    while IFS=$'\t' read -r id status labels rest; do
        [[ -n "$id" ]] || continue
        [[ "$status" == open ]] || continue
        # labels is a comma-separated field; a landed: label anywhere in it qualifies.
        [[ ",$labels," == *,landed:* ]] || continue
        printf '%s\n' "$id"
    done < <(/opt/homebrew/bin/bash "$ENUMERATE" --kind plan)
}

# close_one <id> <secs> — close exactly ONE bug in a timeout-bounded child. Returns
# 0 on close, 124 on a wedged (timed-out) close, or the close's own non-zero. The
# close itself takes the store lock via with_store_lock (single write under the
# lock — PR #75 invariant); the timeout wraps that whole locked child so a wedge
# cannot strand the run. Not re-wrapped in a second outer lock (self-deadlock guard).
close_one() {
    local id="$1" secs="$2" tb
    tb="$(timeout_bin)"
    if [[ -n "$tb" ]]; then
        "$tb" "$secs" /opt/homebrew/bin/bash "${BASH_SOURCE[0]}" --close-locked "$id"
    else
        /opt/homebrew/bin/bash "${BASH_SOURCE[0]}" --close-locked "$id"
    fi
}

# _close_locked <id> — the single locked close write. Takes the store lock, then
# runs `git bug bug status close` through with_gitbug_lock. This is the ONLY store
# write the script performs; it is invoked as a fresh child (--close-locked) so the
# per-close timeout in close_one bounds exactly one write per process (chunked).
_close_locked() {
    local id="$1"
    with_store_lock with_gitbug_lock git bug bug status close "$id"
}

# shellcheck source-path=SCRIPTDIR source=lib/plan-bug-backfill-close-lib.sh
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/plan-bug-backfill-close-lib.sh"

# cmd_one <id> — close exactly one bug (the chunk-per-process form a wedged retry
# drives). Idempotent: an already-closed bug is a SKIP. Timeout-bounded like the loop.
cmd_one() {
    local id="" secs="$BACKFILL_CLOSE_TIMEOUT"
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --timeout) secs="${2:-}" && shift 2 ;;
            *)
                [[ -z "$id" ]] || die "--one takes exactly one id"
                id="$1" && shift
                ;;
        esac
    done
    [[ -n "$id" ]] || die "--one: an id is required"
    [[ "$secs" =~ ^[0-9]+$ ]] || die "--one: --timeout must be a whole number of seconds (got '$secs')"
    gitbug_available || die "git-bug not available — cannot close the plan-bug"

    local json st
    json="$(with_store_lock _read_bug_json "$id")"
    [[ -n "$json" ]] || die "--one: no bug '$id' in the store"
    st="$(printf '%s' "$json" | jq -r '.status')"
    if [[ "$st" != open ]]; then
        echo "SKIP=${id}"
        return 0
    fi
    local rc=0
    close_one "$id" "$secs" || rc=$?
    if [[ "$rc" -eq 124 ]]; then
        die "--one: WEDGED on '${id}' — close timed out after ${secs}s (git-bug 0.10.1 deadlock). Re-run to retry."
    elif [[ "$rc" -ne 0 ]]; then
        die "--one: FAILED on '${id}' (close exit ${rc})."
    fi
    echo "CLOSED=${id}"
}

main() {
    local first="${1:-}"
    case "$first" in
        # Internal: the fresh-child locked close close_one spawns. Not a public form.
        --close-locked)
            shift
            [[ -n "${1:-}" ]] || die "--close-locked: an id is required"
            _close_locked "$1"
            ;;
        --one)
            shift
            cmd_one "$@"
            ;;
        -h | --help)
            sed -n '2,60p' "$0" | sed 's/^# \{0,1\}//'
            exit 1
            ;;
        *) cmd_backfill "$@" ;;
    esac
}

# Run only when executed directly; a `source` (bats) leaves the functions callable
# without invoking main.
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
