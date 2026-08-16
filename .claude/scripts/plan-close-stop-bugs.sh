#!/usr/bin/env bash
# when: a plan has landed (or is being land-prepped) and any open plan-stop-triage
#   kind:bug entries for that plan are now stale and should be closed automatically.
# usage: plan-close-stop-bugs.sh --plan <slug> [--dry-run] [--timeout <secs>]
# portability: any
# approved: yes
# plan-close-stop-bugs.sh — close stale plan-stop-triage kind:bug entries when
# their parent plan lands.
#
# plan-stop-triage.sh auto-files a kind:bug each time plan-implement STOPs on a
# genuine failure. When the plan subsequently completes and lands successfully those
# STOP bugs are obsolete, but nothing in the land path ever closed them. This script
# is the missing closure step: given a plan slug, it finds every open kind:bug whose
# title matches the plan-stop-triage title pattern and closes them with an explanatory
# comment.
#
# Title pattern (from plan-stop-triage.sh title_for()):
#   "plan-implement STOP: <plan-slug> Phase <N> (<class>)"
# Match predicate: title starts with "plan-implement STOP: <slug> Phase "
#
# Called by plan-land-prep.sh (Step 5b) with the landing plan slug. Also callable
# standalone for any already-landed plan whose STOP bugs were not cleaned up.
#
# Enumeration goes through the shared plan-bug-enumerate.sh — the reliable kind-scoped
# ref-based listing — NOT `git bug ls`, whose bleve index is stale on git-bug 0.10.1.
# Every store write serializes under the shared with_store_lock (PR #75 invariant):
# enumerate first (validate), then take the lock for each write, release.
#
# Deadlock-safety (git-bug 0.10.1): each close runs in a timeout-bounded fresh child
# process (--close-locked dispatch), mirroring plan-bug-backfill-close.sh. A wedged
# close times out and prints a warning; the next bug is still attempted.
#
# Usage
# -----
#   plan-close-stop-bugs.sh --plan <slug> [--dry-run] [--timeout <secs>]
#       → close every open plan-stop-triage kind:bug for <slug>. Prints:
#           CLOSED=<id>        a bug was closed and commented
#           WOULD-CLOSE=<id>   (dry-run) would close this bug
#           NONE               no matching open stop-bugs found for this plan
#           SKIP-GITBUG        git-bug not available; skipped gracefully
#         --dry-run: report without writing.
#         --timeout <secs>: per-close timeout (default 120; guards against
#           git-bug 0.10.1 write deadlock; overridable via CLOSE_STOP_BUGS_TIMEOUT).
#         git-bug unavailable → prints SKIP-GITBUG, exits 0 (graceful skip).
#
# Exit: 0 on success or graceful skip; 1 on bad arguments only.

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

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly ENUMERATE="$DIR/plan-bug-enumerate.sh"

: "${CLOSE_STOP_BUGS_TIMEOUT:=120}"

die() {
    echo "Error: $1" >&2
    exit 1
}

# Sourced AFTER die so the helper keeps this script's own die. Provides
# with_store_lock / with_gitbug_lock for store reads and writes.
# shellcheck disable=SC1091
source "${HARNESS_LIB_GITBUG_STORE_LOCK:=$(harness exec --path lib/gitbug-store-lock.sh)}"
export HARNESS_LIB_GITBUG_STORE_LOCK

# gitbug_available — true iff a git-bug the script can drive is present.
gitbug_available() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# timeout_bin — the coreutils timeout binary (brew installs `timeout`; some hosts
# only have the g-prefixed `gtimeout`). Empty if neither is present.
timeout_bin() {
    if command -v timeout >/dev/null 2>&1; then
        printf 'timeout'
    elif command -v gtimeout >/dev/null 2>&1; then
        printf 'gtimeout'
    fi
}

# stop_bug_ids_for_plan <slug> — emit, one per line, the id of every open kind:bug
# whose title starts with "plan-implement STOP: <slug> Phase ". Enumeration goes
# through the shared plan-bug-enumerate.sh (reliable ref-based listing); title
# filtering is a pure string prefix match — no per-bug store reads.
stop_bug_ids_for_plan() {
    local slug="$1"
    local prefix="plan-implement STOP: ${slug} Phase "
    local id status labels title
    while IFS=$'\t' read -r id status labels title; do
        [[ -n "$id" ]] || continue
        [[ "$title" == "${prefix}"* ]] || continue
        printf '%s\n' "$id"
    done < <(/opt/homebrew/bin/bash "$ENUMERATE" --kind bug --status open)
}

# _close_locked <id> <slug> — close one bug and add an explanatory comment.
# Both writes run under the shared store lock (two sequential lock acquisitions
# per the "one CLI per with_store_lock" contract). Internal: only called via
# the --close-locked child-process dispatch so close_one can bound it with timeout.
_close_locked() {
    local id="$1" slug="$2"
    with_store_lock with_gitbug_lock git bug bug status close "$id"
    with_store_lock with_gitbug_lock git bug bug comment new "$id" \
        -m "Closed automatically: plan \`${slug}\` has landed successfully. This STOP condition was resolved before or during plan completion and no longer requires action."
}

# close_one <id> <slug> <secs> — close one bug in a timeout-bounded fresh child.
# Returns 0 on success, 124 on timeout (git-bug 0.10.1 deadlock), or the close's
# own non-zero exit code.
close_one() {
    local id="$1" slug="$2" secs="$3" tb
    tb="$(timeout_bin)"
    if [[ -n "$tb" ]]; then
        "$tb" "$secs" /opt/homebrew/bin/bash "${BASH_SOURCE[0]}" --close-locked "$id" "$slug"
    else
        /opt/homebrew/bin/bash "${BASH_SOURCE[0]}" --close-locked "$id" "$slug"
    fi
}

cmd_close() {
    local plan="" dry=false secs="$CLOSE_STOP_BUGS_TIMEOUT"
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --plan)    plan="${2:-}"  && shift 2 ;;
            --dry-run) dry=true       && shift   ;;
            --timeout) secs="${2:-}"  && shift 2 ;;
            *) die "unknown argument '$1'" ;;
        esac
    done
    [[ -n "$plan" ]] || die "--plan <slug> is required"
    [[ "$secs" =~ ^[0-9]+$ ]] || die "--timeout must be a whole number of seconds (got '$secs')"

    if ! gitbug_available; then
        echo "SKIP-GITBUG"
        return 0
    fi

    # Build the work-list FIRST outside any lock (enumerate before writes — PR #75).
    # Use while-read (never mapfile) to drain into the array.
    local ids=() line
    while IFS= read -r line; do
        [[ -n "$line" ]] || continue
        ids+=("$line")
    done < <(stop_bug_ids_for_plan "$plan")

    if [[ ${#ids[@]} -eq 0 ]]; then
        echo "NONE"
        return 0
    fi

    local id rc
    for id in "${ids[@]}"; do
        if [[ "$dry" == true ]]; then
            echo "WOULD-CLOSE=${id}"
            continue
        fi
        rc=0
        close_one "$id" "$plan" "$secs" || rc=$?
        if [[ "$rc" -eq 124 ]]; then
            echo "Warning: WEDGED on '${id}' — close timed out after ${secs}s (git-bug 0.10.1 deadlock); skipping" >&2
            continue
        elif [[ "$rc" -ne 0 ]]; then
            echo "Warning: FAILED on '${id}' (exit ${rc}); skipping" >&2
            continue
        fi
        echo "CLOSED=${id}"
    done
}

main() {
    case "${1:-}" in
        # Internal: the fresh-child locked close+comment that close_one spawns.
        --close-locked)
            shift
            local id="${1:-}" slug="${2:-}"
            [[ -n "$id" ]]   || die "--close-locked: id is required"
            [[ -n "$slug" ]] || die "--close-locked: slug is required"
            _close_locked "$id" "$slug"
            ;;
        -h | --help | "")
            sed -n '2,60p' "$0" | sed 's/^# \{0,1\}//'
            exit 1
            ;;
        *) cmd_close "$@" ;;
    esac
}

# Run only when executed directly; a `source` (bats) leaves the functions callable
# for direct unit testing (mirrors plan-stop-triage.sh / plan-bug-backfill-close.sh).
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
