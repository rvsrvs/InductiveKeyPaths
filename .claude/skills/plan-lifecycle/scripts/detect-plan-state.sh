#!/opt/homebrew/bin/bash
# Usage: detect-plan-state.sh <PLAN_NUMBER>
# Outputs: MISSING | UNREVIEWED | IN_PROGRESS | COMPLETE
#
# State rules:
#   MISSING    — plans/Plan<N>.md does not exist
#   UNREVIEWED — plan file exists; no checklist item has [x]
#   IN_PROGRESS — at least one [x] but at least one [ ] or [~] or [!]
#   COMPLETE   — every checklist item is [x] (no [ ], [~], or [!])

set -euo pipefail

if [[ $# -ne 1 ]]; then
    echo "Usage: detect-plan-state.sh <PLAN_NUMBER>" >&2
    exit 1
fi

PLAN_NUMBER="$1"
REPO=$(git rev-parse --show-toplevel)
PLAN_FILE="$REPO/plans/Plan${PLAN_NUMBER}.md"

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
