#!/opt/homebrew/bin/bash
# Usage: detect-plan-state.sh <PLAN_ID>
# Outputs: MISSING | UNREVIEWED | IN_PROGRESS | COMPLETE
#
# <PLAN_ID> is dual-form (Plan 3.8): a Dewey-decimal label (e.g. 2.16 → Plan2.16.md)
# or a date-slug (e.g. 2026-07-27-affine-traversal → 2026-07-27-affine-traversal.md).
# Resolution is delegated to the shared .claude/scripts/parse-plan-id.sh so both
# forms map to the right plans/*.md through one place.
#
# State rules:
#   MISSING    — the resolved plans/*.md does not exist
#   UNREVIEWED — plan file exists; no checklist item has [x]
#   IN_PROGRESS — at least one [x] but at least one [ ] or [~] or [!]
#   COMPLETE   — every checklist item is [x] (no [ ], [~], or [!])

set -euo pipefail

if [[ $# -ne 1 ]]; then
    echo "Usage: detect-plan-state.sh <PLAN_ID>" >&2
    exit 1
fi

PLAN_ID="$1"
REPO=$(git rev-parse --show-toplevel)
# Resolve the plan id (Dewey or date-slug) to its bare file name via the shared
# dual-form resolver; it exits 1 on a malformed id, which propagates here.
PLAN_FILE_NAME="$(bash "$REPO/.claude/scripts/parse-plan-id.sh" "$PLAN_ID" | sed -n 's/^PLAN_FILE=//p')"
PLAN_FILE="$REPO/plans/${PLAN_FILE_NAME}"

if [[ ! -f "$PLAN_FILE" ]]; then
    echo "MISSING"
    exit 0
fi

# Count checked items [x] and unchecked/in-progress/blocked items [ ] / [~] / [!]
CHECKED=$(grep -cE '^\- \[x\]' "$PLAN_FILE" 2>/dev/null || true)
UNCHECKED=$(grep -cE '^\- \[ \]|^\- \[~\]|^\- \[!\]' "$PLAN_FILE" 2>/dev/null || true)

if [[ "$CHECKED" -eq 0 ]]; then
    echo "UNREVIEWED"
elif [[ "$UNCHECKED" -gt 0 ]]; then
    echo "IN_PROGRESS"
else
    echo "COMPLETE"
fi
