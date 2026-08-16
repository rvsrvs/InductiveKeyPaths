#!/usr/bin/env bash
# Check that the plan file for a given plan number exists on the current branch.
# Usage: check-plan-file.sh PLAN
# Exits 0 if found (prints the resolved path), 1 if missing.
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
set -euo pipefail
PLAN="${1:?Usage: check-plan-file.sh PLAN}"
REPO="$(git rev-parse --show-toplevel)"
resolve="$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-resolve.sh" "$PLAN" 2>&1)" || {
    echo "MISSING: could not resolve plan '$PLAN' — wrong branch or plan not yet created" >&2
    exit 1
}
PLAN_FILE="$REPO/plans/$(sed -n 's/^PLAN_FILE=//p' <<<"$resolve")"
[[ -f "$PLAN_FILE" ]] || {
    echo "MISSING: plan file not found at '$PLAN_FILE'" >&2
    exit 1
}
echo "$PLAN_FILE"
