#!/opt/homebrew/bin/bash
# Shared fixture helpers for gh-pr-create test suites.
# Loaded via:  load 'lib/test-utils.bash'  inside each .bats file.

# Absolute path to the script under test, resolved relative to this file
# (tests/lib/ → scripts/).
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
