#!/usr/bin/env bash
# when: a long script must keep a failure log and optionally heartbeat while it waits
# usage: source .claude/scripts/lib/diagnostic-log.sh && diag_init <label>
# approved: yes

# Sourceable. No set -e.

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
[[ -n "${DIAGNOSTIC_LOG_LIB_SOURCED:-}" ]] && return 0
DIAGNOSTIC_LOG_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/test-isolation.sh"
require_test_isolation "diagnostic-log.sh" || {
    unset DIAGNOSTIC_LOG_LIB_SOURCED
    return 1
}

_diag_on_exit() {
    local rc=$?
    [[ -n "${DIAG_LOG_PATH:-}" ]] || return "$rc"
    # Restore stdio so the tee process-substitution sees EOF before we unlink.
    if [[ -n "${_DIAG_SAVED_FDS:-}" ]]; then
        exec 1>&3 2>&4
        exec 3>&- 4>&-
        unset _DIAG_SAVED_FDS
    fi
    if [[ "$rc" -eq 0 ]]; then
        rm -f "$DIAG_LOG_PATH"
    else
        echo "diagnostic log kept: $DIAG_LOG_PATH" >&2
    fi
    return "$rc"
}

diag_init() {
    local label="${1:-diag}"
    DIAG_LOG_PATH="$(mktemp "${TMPDIR:-/tmp}/diag-${label}.XXXXXX")"
    if [[ -n "${_DIAG_SKIP:-}" ]]; then
        return 0
    fi
    exec 3>&1 4>&2
    _DIAG_SAVED_FDS=1
    exec > >(tee -a "$DIAG_LOG_PATH") 2>&1
    trap '_diag_on_exit' EXIT
}

diag_section() {
    printf '\n== %s ==\n' "${1:-section}"
}

diag_capture_var() {
    local name="$1"
    printf '%s=%s\n' "$name" "${!name-}"
}

diag_mktemp() {
    mktemp "${TMPDIR:-/tmp}/diag-tmp.XXXXXX"
}

start_heartbeat() {
    local interval="${1:-30}"
    (
        while true; do
            printf 'heartbeat %s\n' "$(date '+%H:%M:%S')" >&2
            sleep "$interval"
        done
    ) &
    HEARTBEAT_PID=$!
}

stop_heartbeat() {
    [[ -n "${HEARTBEAT_PID:-}" ]] || return 0
    kill "$HEARTBEAT_PID" 2>/dev/null || true
    wait "$HEARTBEAT_PID" 2>/dev/null || true
}
