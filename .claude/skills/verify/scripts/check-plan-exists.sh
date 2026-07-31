#!/opt/homebrew/bin/bash
# Usage: check-plan-exists.sh PLAN-PHASE
# Outputs: OK if the plan file exists, MISSING if not.
# Example: check-plan-exists.sh 2.12/2 → checks plans/Plan2.12.md
#          check-plan-exists.sh 2026-07-27-affine-traversal/2 → checks plans/2026-07-27-affine-traversal.md
#
# The plan id is dual-form (Plan 3.8): a Dewey-decimal label or a date-slug.
# Resolution is delegated to the shared .claude/scripts/parse-plan-id.sh. The
# PLAN-PHASE separator is "/", so the slug's own internal hyphens are preserved.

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
