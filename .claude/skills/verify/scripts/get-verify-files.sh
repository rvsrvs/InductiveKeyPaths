#!/opt/homebrew/bin/bash
# Usage: get-verify-files.sh [--phase PLAN-PHASE]
# Outputs: newline-separated list of files to verify, or an error message to stderr with exit 1.
#
# With --phase: returns files changed in HEAD~1..HEAD (the phase commit).
# Without --phase: returns staged files (git diff --cached --name-only).
# If neither source yields files: exits 1 with a descriptive error.

set -euo pipefail

PHASE_ARG=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --phase)
            PHASE_ARG="$2"
            shift 2
            ;;
        *)
            echo "Unknown argument: $1" >&2
            exit 1
            ;;
    esac
done

if [[ -n "$PHASE_ARG" ]]; then
    FILES=$(git diff HEAD~1 HEAD --name-only 2>/dev/null)
else
    FILES=$(git diff --cached --name-only 2>/dev/null)
fi

if [[ -z "$FILES" ]]; then
    echo "ERROR: No files to verify. Supply --phase or stage files before invoking /verify." >&2
    exit 1
fi

printf '%s\n' "$FILES"
