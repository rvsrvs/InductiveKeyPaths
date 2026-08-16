#!/usr/bin/env bash
# when: sourced by any script needing the sibling wiki repo clone path
# usage: source .claude/scripts/lib/wiki-sibling-path.sh && echo "$WIKI_SIBLING_PATH"
# approved: yes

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
[[ -n "${WIKI_SIBLING_PATH_LIB_SOURCED:-}" ]] && return 0
WIKI_SIBLING_PATH_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/test-isolation.sh"
require_test_isolation "wiki-sibling-path.sh" || {
    unset WIKI_SIBLING_PATH_LIB_SOURCED
    return 1
}

if [[ -z "${WIKI_SIBLING_PATH:-}" ]]; then
    WIKI_SIBLING_PATH=$(git config wiki.siblingPath 2>/dev/null || true)
fi
export WIKI_SIBLING_PATH
