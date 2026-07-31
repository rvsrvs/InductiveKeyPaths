#!/opt/homebrew/bin/bash
# Shared fixture helpers for gh-pr-merge test suites.
# Loaded via:  load 'lib/test-utils.bash'  inside each .bats file.

# Absolute path to the script under test, resolved relative to this file
# (tests/lib/ → scripts/).
_GH_PR_MERGE_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"
# Consumed by plan-final-tag.bats via `load 'lib/test-utils.bash'`; shellcheck
# cannot see the cross-file use.
# shellcheck disable=SC2034
PLAN_FINAL_TAG="${_GH_PR_MERGE_DIR}/scripts/plan-final-tag.sh"

# Repo root, for tests that build a throwaway repo mirroring the layout the
# scripts need (e.g. a copy of .claude/scripts/parse-plan-id.sh). Consumed by
# plan-final-tag.bats; shellcheck cannot see the cross-file use.
# shellcheck disable=SC2034
REPO_ROOT="$(cd "${_GH_PR_MERGE_DIR}/../../.." && pwd)"

# ---------------------------------------------------------------------------
# emitted <output> <KEY>
#
# Prints the value of a KEY=value line from the script's stdout, or nothing if
# the key was not emitted.
# ---------------------------------------------------------------------------
emitted() {
    printf '%s\n' "$1" | sed -n "s/^$2=//p"
}
