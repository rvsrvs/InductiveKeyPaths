#!/usr/bin/env bash
# enumerate-compliance-queue.sh — list open bugs needing a compliance check.
# Output: one full bug ID per line.
# Usage: enumerate-compliance-queue.sh [--all]
#   --all  include all open bugs (even pre-labeled); default = untagged only.
# Project-bound: resolves plan-bug-enumerate.sh via repo root.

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

ALL=false
while [[ $# -gt 0 ]]; do
    case "$1" in
        --all)
            ALL=true
            shift
            ;;
        *)
            echo "enumerate-compliance-queue.sh: unknown arg: $1" >&2
            exit 1
            ;;
    esac
done

REPO=$(git rev-parse --show-toplevel)

if [[ "$ALL" == "true" ]]; then
    /opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-bug-enumerate.sh" --kind bug |
        awk -F'\t' '$3 !~ /needs-actionability/ && $3 !~ /compliance-ok/ { print $1 }'
else
    /opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-bug-enumerate.sh" --kind bug |
        awk -F'\t' '$3 !~ /priority:P[0-3]/ && $3 !~ /needs-actionability/ && $3 !~ /compliance-ok/ { print $1 }'
fi
