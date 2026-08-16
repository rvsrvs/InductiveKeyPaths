#!/usr/bin/env bash
# plan-bug-backfill-close-lib.sh — sourceable cmd_backfill helper.
# Not an executable. No set -e. Do not clobber SCRIPT_DIR.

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
[[ -n "${_PLAN_BUG_BACKFILL_CLOSE_LIB_SOURCED:-}" ]] && return 0
_PLAN_BUG_BACKFILL_CLOSE_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "plan-bug-backfill-close-lib.sh" || {
    unset _PLAN_BUG_BACKFILL_CLOSE_LIB_SOURCED
    return 1
}

: "${BACKFILL_CLOSE_TIMEOUT:=120}"

if ! declare -F die >/dev/null 2>&1; then
    die() {
        echo "Error: $1" >&2
        exit 1
    }
fi

_backfill_process_id() {
    local id="$1" secs="$2" dry="$3" rc=0
    if [[ "$dry" == true ]]; then
        echo "WOULD-CLOSE=${id}"
        return 0
    fi
    close_one "$id" "$secs" || rc=$?
    if [[ "$rc" -eq 124 ]]; then
        die "backfill: WEDGED on '${id}' — close timed out after ${secs}s (git-bug 0.10.1 deadlock). Re-run to resume; this bug is retried, already-closed bugs are skipped."
    elif [[ "$rc" -ne 0 ]]; then
        die "backfill: FAILED on '${id}' (close exit ${rc}). Re-run to resume."
    fi
    echo "CLOSED=${id}"
    closed_n=$((closed_n + 1))
}

cmd_backfill() {
    local dry=false secs="$BACKFILL_CLOSE_TIMEOUT"
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --dry-run) dry=true && shift ;;
            --timeout) secs="${2:-}" && shift 2 ;;
            *) die "backfill: unknown argument '$1'" ;;
        esac
    done
    [[ "$secs" =~ ^[0-9]+$ ]] || die "backfill: --timeout must be a whole number of seconds (got '$secs')"
    gitbug_available || die "git-bug not available — cannot close plan-bugs"

    local ids=() line
    while IFS= read -r line; do
        [[ -n "$line" ]] || continue
        ids+=("$line")
    done < <(landed_open_plan_ids)

    local total=${#ids[@]}
    closed_n=0
    if [[ "$total" -eq 0 ]]; then
        echo "# backfill: 0 landed-but-open kind:plan bugs — nothing to close"
        return 0
    fi

    local dry_note=""
    [[ "$dry" == true ]] && dry_note=" (dry-run)"
    echo "# backfill: ${total} landed-but-open kind:plan bug(s), per-close timeout=${secs}s${dry_note}"
    local id
    for id in "${ids[@]}"; do
        _backfill_process_id "$id" "$secs" "$dry"
    done

    if [[ "$dry" == true ]]; then
        echo "# backfill (dry-run): ${total} bug(s) would close; store unchanged"
    else
        echo "# backfill: closed ${closed_n} of ${total} bug(s)"
    fi
}
