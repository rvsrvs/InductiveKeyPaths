#!/usr/bin/env bash
# Shared fixture helpers for plan-lifecycle test suites.
# Loaded via:  load 'lib/test-utils.bash'  inside each .bats file.

# Absolute path to the script under test, resolved relative to this file
# (tests/lib/ → scripts/).
_PLAN_LIFECYCLE_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"
# Consumed by detect-plan-state.bats via `load 'lib/test-utils.bash'`; shellcheck
# cannot see the cross-file use.
# shellcheck disable=SC2034
DETECT_PLAN_STATE="${_PLAN_LIFECYCLE_DIR}/scripts/detect-plan-state.sh"
