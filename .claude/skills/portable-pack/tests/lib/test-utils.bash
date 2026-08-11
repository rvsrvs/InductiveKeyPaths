#!/opt/homebrew/bin/bash
# Shared fixture helpers for portable-pack test suites.
# Loaded via:  load 'lib/test-utils.bash'  inside each .bats file.

# Absolute path to the skill dir, resolved relative to this file
# (tests/lib/ -> portable-pack/).
_PORTABLE_PACK_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"

# Consumed by deploy.bats via `load`; shellcheck can't see the cross-file use.
# shellcheck disable=SC2034
DEPLOY_SH="${_PORTABLE_PACK_DIR}/scripts/deploy.sh"

# Path to the check-portability.sh script (skill-review sibling).
# Resolve by walking up from this skill to the shared .claude/ root.
_CLAUDE_DIR="$(cd "${_PORTABLE_PACK_DIR}/../.." && pwd)"
# Consumed by deploy.bats via `load`; shellcheck can't see the cross-file use.
# shellcheck disable=SC2034
CHECK_PORTABILITY="${_CLAUDE_DIR}/skills/skill-review/scripts/check-portability.sh"
