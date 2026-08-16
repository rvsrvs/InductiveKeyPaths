#!/usr/bin/env bash
# when: sourced by any wiki skill to locate the wt/wiki worktree from any session context
# usage: source .claude/scripts/lib/wiki-root.sh && echo "$WIKI_ROOT"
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
[[ -n "${WIKI_ROOT_LIB_SOURCED:-}" ]] && return 0
WIKI_ROOT_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/test-isolation.sh"
require_test_isolation "wiki-root.sh" || {
    unset WIKI_ROOT_LIB_SOURCED
    return 1
}

GIT_COMMON_DIR=$(git rev-parse --git-common-dir 2>/dev/null) || {
    echo "ERROR: not inside a git repository" >&2
    exit 1 # exit terminates the sourcing process — missing git repo is fatal for callers
}
if [[ "$GIT_COMMON_DIR" == ".git" ]]; then
    if [[ -n "${BATS_TEST_FILENAME:-}" && -n "${PROJECT_ROOT:-}" ]]; then
        MAIN_ROOT="$PROJECT_ROOT"
    else
        MAIN_ROOT="$(git rev-parse --show-toplevel)"
    fi
else
    # Use git's canonical path resolution (handles filesystem symlinks)
    MAIN_ROOT="$(git -C "$(dirname "$GIT_COMMON_DIR")" rev-parse --show-toplevel)"
fi
WIKI_ROOT="$MAIN_ROOT/.worktrees/wiki"
if [[ ! -d "$WIKI_ROOT" ]]; then
    echo "ERROR: wiki worktree not found at $WIKI_ROOT" >&2
    echo "Run: git worktree add .worktrees/wiki wt/wiki" >&2
    exit 1 # exit terminates the sourcing process — missing wiki worktree is fatal for callers
fi
# WIKI_ROOT — worktree-based path (always set; primary wiki access path).
# For the legacy sibling clone path (separate <repo>.wiki.git clone on disk),
# source lib/wiki-sibling-path.sh to get $WIKI_SIBLING_PATH.
# Configure via: git config wiki.siblingPath /path/to/InductiveKeyPath_wiki
# or set $WIKI_SIBLING_PATH in the environment before sourcing.
export WIKI_ROOT MAIN_ROOT
