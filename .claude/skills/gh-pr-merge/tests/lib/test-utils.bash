#!/usr/bin/env bash
# Shared fixture helpers for gh-pr-merge test suites.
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
