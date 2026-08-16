#!/usr/bin/env bash
# Shared fixture helpers for portable-pack test suites.
# Loaded via:  load 'lib/test-utils.bash'  inside each .bats file.

# Absolute path to the skill dir, resolved relative to this file
# (tests/lib/ -> portable-pack/).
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
_PORTABLE_PACK_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"

# Consumed by deploy.bats via `load`; shellcheck can't see the cross-file use.
# shellcheck disable=SC2034
DEPLOY_SH="${_PORTABLE_PACK_DIR}/scripts/deploy.sh"

# Path to the check-portability.sh script (shared .claude/scripts/, moved there by B1).
# Resolve by walking up from this skill to the shared .claude/ root.
_CLAUDE_DIR="$(cd "${_PORTABLE_PACK_DIR}/../.." && pwd)"
# Consumed by deploy.bats via `load`; shellcheck can't see the cross-file use.
# shellcheck disable=SC2034
CHECK_PORTABILITY="${_CLAUDE_DIR}/scripts/check-portability.sh"
