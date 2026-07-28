#!/opt/homebrew/bin/bash
# Usage: check-plan-exists.sh PLAN-PHASE
# Outputs: OK if the plan file exists, MISSING if not.
# Example: check-plan-exists.sh 2.12/2 → checks plans/Plan2.12.md

set -euo pipefail

if [[ $# -ne 1 ]]; then
    echo "Usage: check-plan-exists.sh PLAN-PHASE" >&2
    exit 1
fi

PLAN_PHASE="$1"
# Extract plan number: the part before the first "/"
PLAN="${PLAN_PHASE%%/*}"

REPO=$(git rev-parse --show-toplevel)
PLAN_FILE="$REPO/plans/Plan${PLAN}.md"

if [[ -f "$PLAN_FILE" ]]; then
    echo "OK"
else
    echo "MISSING"
fi
