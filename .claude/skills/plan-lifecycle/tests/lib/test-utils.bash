#!/opt/homebrew/bin/bash
# Shared fixture helpers for plan-lifecycle test suites.
# Loaded via:  load 'lib/test-utils.bash'  inside each .bats file.

# Absolute path to the script under test, resolved relative to this file
# (tests/lib/ → scripts/).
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
