#!/opt/homebrew/bin/bash
# Check that the plan file for a given plan number exists on the current branch.
# Usage: check-plan-file.sh PLAN
# Exits 0 if found (prints the resolved path), 1 if missing.
# approved: yes
set -euo pipefail
PLAN="${1:?Usage: check-plan-file.sh PLAN}"
REPO="$(git rev-parse --show-toplevel)"
PLAN_FILE="$REPO/plans/Plan${PLAN}.md"
if [[ -f "$PLAN_FILE" ]]; then
    echo "$PLAN_FILE"
else
    echo "MISSING: plans/Plan${PLAN}.md — this worktree is on the wrong branch or the plan file was not yet created" >&2
    exit 1
fi
