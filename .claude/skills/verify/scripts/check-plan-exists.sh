#!/usr/bin/env bash
# when: verify needs to check whether a plan file exists before attempting phase-review;
#   called internally by the verify skill with a PLAN-PHASE argument.
# usage: check-plan-exists.sh PLAN-PHASE  (e.g. 2026-07-28-my-plan/2)
# approved: no
# Outputs: OK if the plan file exists, MISSING if not.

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

if [[ $# -ne 1 ]]; then
    echo "Usage: check-plan-exists.sh PLAN-PHASE" >&2
    exit 1
fi

PLAN_PHASE="$1"
# Extract the plan id: the part before the first "/".
PLAN="${PLAN_PHASE%%/*}"

REPO=$(git rev-parse --show-toplevel)
# Resolve the plan id (Dewey or date-slug) to its bare file name via the shared
# dual-form resolver. A malformed id has no resolvable file → MISSING, matching
# the existing OK/MISSING contract (never propagate the resolver's exit 1).
PLAN_FILE_NAME="$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/parse-plan-id.sh" "$PLAN" 2>/dev/null | sed -n 's/^PLAN_FILE=//p' || true)"

if [[ -n "$PLAN_FILE_NAME" && -f "$REPO/plans/${PLAN_FILE_NAME}" ]]; then
    echo "OK"
else
    echo "MISSING"
fi
