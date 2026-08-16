#!/usr/bin/env bash
# usage: get-verify-files.sh [--phase PLAN-PHASE] [--branch [BASE_REF]]
# Outputs: newline-separated list of files to verify, or an error message to stderr with exit 1.
#
# --phase PLAN-PHASE : returns files changed in HEAD~1..HEAD (the phase commit).
# --branch [BASE_REF]: returns files changed in BASE_REF..HEAD (PR/branch diff).
#                      BASE_REF defaults to origin/master when omitted.
# (neither)          : returns staged files (git diff --cached --name-only).
# If no source yields files: exits 1 with a descriptive error.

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

PHASE_ARG=""
BRANCH_MODE=false
BASE_REF="origin/master"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --phase)
            PHASE_ARG="${2:?--phase requires a value}"
            shift 2
            ;;
        --branch)
            BRANCH_MODE=true
            # Optional BASE_REF: consume next arg only if it doesn't start with --
            if [[ $# -gt 1 && "${2:-}" != --* ]]; then
                BASE_REF="$2"
                shift 2
            else
                shift 1
            fi
            ;;
        *)
            echo "Unknown argument: $1" >&2
            exit 1
            ;;
    esac
done

if [[ -n "$PHASE_ARG" ]]; then
    FILES=$(git diff HEAD~1 HEAD --name-only 2>/dev/null)
elif [[ "$BRANCH_MODE" == true ]]; then
    FILES=$(git diff "${BASE_REF}..HEAD" --name-only 2>/dev/null)
else
    FILES=$(git diff --cached --name-only 2>/dev/null)
fi

if [[ -z "$FILES" ]]; then
    echo "ERROR: No files to verify. Supply --phase, --branch, or stage files before invoking /verify." >&2
    exit 1
fi

printf '%s\n' "$FILES"
