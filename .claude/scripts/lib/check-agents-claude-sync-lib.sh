#!/usr/bin/env bash
# check-agents-claude-sync-lib.sh — sourceable table/marker checks.
# Not an executable. No set -e. Do not clobber SCRIPT_DIR.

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
[[ -n "${_CHECK_AGENTS_CLAUDE_SYNC_LIB_SOURCED:-}" ]] && return 0
_CHECK_AGENTS_CLAUDE_SYNC_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/test-isolation.sh"
require_test_isolation "check-agents-claude-sync-lib.sh" || {
    unset _CHECK_AGENTS_CLAUDE_SYNC_LIB_SOURCED
    return 1
}

check_worktree_table() {
    local claude="$1" agents="$2"
    local claude_rows agents_rows
    claude_rows="$(extract_worktree_rows "$claude")"
    agents_rows="$(extract_worktree_rows "$agents")"
    if [ -z "$claude_rows" ]; then
        echo "check-agents-claude-sync: no worktree->branch table found in $claude" >&2
        return 1
    fi
    if [ "$claude_rows" != "$agents_rows" ]; then
        echo "DRIFT: worktree->branch table differs between CLAUDE.md and AGENTS.md" >&2
        echo "--- CLAUDE.md rows ---" >&2
        printf '%s\n' "$claude_rows" >&2
        echo "--- AGENTS.md rows ---" >&2
        printf '%s\n' "$agents_rows" >&2
        return 1
    fi
    return 0
}

check_constraint_markers() {
    local claude="$1" agents="$2" marker in_claude in_agents rc=0
    while IFS= read -r marker; do
        [ -n "$marker" ] || continue
        in_claude=0
        in_agents=0
        grep -qE "$marker" "$claude" && in_claude=1
        grep -qE "$marker" "$agents" && in_agents=1
        if [ "$in_claude" -ne "$in_agents" ]; then
            echo "DRIFT: constraint marker present in only one file: /$marker/" >&2
            echo "  CLAUDE.md: $in_claude  AGENTS.md: $in_agents" >&2
            rc=1
        elif [ "$in_claude" -eq 0 ]; then
            echo "DRIFT: constraint marker missing from BOTH files: /$marker/" >&2
            rc=1
        fi
    done < <(constraint_markers)
    return "$rc"
}
