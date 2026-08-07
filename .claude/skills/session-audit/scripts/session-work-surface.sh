#!/opt/homebrew/bin/bash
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
