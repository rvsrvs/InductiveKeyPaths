#!/usr/bin/env bash
# Shared fixture helpers for plan-lifecycle test suites.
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
_PLAN_LIFECYCLE_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"
# Consumed by detect-plan-state.bats via `load 'lib/test-utils.bash'`; shellcheck
# cannot see the cross-file use.
# shellcheck disable=SC2034
DETECT_PLAN_STATE="${_PLAN_LIFECYCLE_DIR}/scripts/detect-plan-state.sh"

# The shared dual-form resolver (Plan 3.8), copied into each fixture repo so
# detect-plan-state.sh resolves a Dewey id or date-slug to its plan file.
# Consumed by detect-plan-state.bats; shellcheck cannot see the cross-file use.
# shellcheck disable=SC2034
PARSE_PLAN_ID="$(cd "${_PLAN_LIFECYCLE_DIR}/../../.." && pwd)/.claude/scripts/parse-plan-id.sh"
