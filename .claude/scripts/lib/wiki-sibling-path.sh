#!/opt/homebrew/bin/bash
# when: sourced by any script needing the sibling wiki repo clone path
# usage: source .claude/scripts/lib/wiki-sibling-path.sh && echo "$WIKI_SIBLING_PATH"
# approved: yes

[[ -n "${WIKI_SIBLING_PATH_LIB_SOURCED:-}" ]] && return 0
WIKI_SIBLING_PATH_LIB_SOURCED=1

if [[ -z "${WIKI_SIBLING_PATH:-}" ]]; then
    WIKI_SIBLING_PATH=$(git config wiki.siblingPath 2>/dev/null || true)
fi
export WIKI_SIBLING_PATH
