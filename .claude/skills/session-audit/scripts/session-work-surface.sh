#!/usr/bin/env bash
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
set -euo pipefail
# when: during /session-audit Step 2 to capture the session's work surface —
#       which .claude/ scripts, skills, and markdown files changed this session
# usage: session-work-surface.sh [--base <ref>]
# approved: no
#
# Prints two sections:
#   === CHANGED .claude/ FILES ===
#   <git diff --stat output>
#   <filtered list of .sh/.js/.md files under .claude/>
#
# The filtered list is evidence of gaps closed this session (new scripts/skills)
# so the analysis agent can mark them as "closed this session" rather than open gaps.

REPO=$(git rev-parse --show-toplevel)
BASE="origin/master"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --base)
            BASE="${2:?--base requires a value}"
            shift 2
            ;;
        -h | --help)
            echo "Usage: session-work-surface.sh [--base <ref>]" >&2
            exit 0
            ;;
        *)
            echo "Error: unknown argument: $1" >&2
            exit 1
            ;;
    esac
done

echo "=== CHANGED .claude/ FILES ==="
git -C "$REPO" diff --stat "${BASE}..HEAD"
git -C "$REPO" diff --name-only "${BASE}..HEAD" |
    grep -E '\.(sh|js|md)$' |
    grep -E '\.claude/' ||
    true
