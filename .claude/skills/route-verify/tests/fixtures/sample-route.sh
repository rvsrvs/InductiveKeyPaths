#!/usr/bin/env bash
# Checked-in sample route function for the route-verify harness self-test.
# It is the canonical §17.1 example: a small, pure route function of state that
# emits a label and holds no judgment. The bats suite asserts its contract via
# the harness (match and mismatch directions).
#
# This file is sourced by the harness, never executed; it defines functions only.

# route_after_validation <error> <attempts>
#   ""    ...  -> execute   (no error: proceed)
#   err  <3   -> retry     (error, budget remains)
#   err  >=3  -> fail      (error, retry budget exhausted — fail closed, §17.3)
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
route_after_validation() {
    local error="${1:-}" attempts="${2:-0}"
    if [[ -z "$error" ]]; then
        echo "execute"
        return
    fi
    if [[ "$attempts" -lt 3 ]]; then
        echo "retry"
        return
    fi
    echo "fail"
}
