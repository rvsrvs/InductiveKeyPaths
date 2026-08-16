#!/usr/bin/env bash
# Shared fixture helpers for gh-pr-create test suites.
# Loaded via:  load 'lib/test-utils.bash'  inside each .bats file.

# Absolute path to the script under test, resolved relative to this file
# (tests/lib/ → scripts/).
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
_GH_PR_CREATE_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"
# Consumed by pr-preflight.bats via `load 'lib/test-utils.bash'`; shellcheck
# cannot see the cross-file use.
# shellcheck disable=SC2034
PR_PREFLIGHT="${_GH_PR_CREATE_DIR}/scripts/pr-preflight.sh"

# ---------------------------------------------------------------------------
# emitted <output> <KEY>
#
# Prints the value of a KEY=value line from the script's stdout, or nothing if
# the key was not emitted. Anchored to line start so the trailing commit-log
# sections are never matched.
# ---------------------------------------------------------------------------
emitted() {
    printf '%s\n' "$1" | sed -n "s/^$2=//p"
}
