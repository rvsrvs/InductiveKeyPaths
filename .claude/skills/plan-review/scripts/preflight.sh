#!/opt/homebrew/bin/bash
# when: starting plan-review — must prove worktree branch, detect harness, require the
#   host workflow port, and resolve the plan target before launching the workflow.
# usage: preflight.sh [<plan-id|slug|PlanN.md>]
# approved: yes
#
# Runs (in order):
#   1) enforce-worktree-branch.sh --preflight  (no --rebase: drafts are often dirty)
#   2) detect-agent-harness.sh --print
#   3) require .claude/workflows/plan-review.js or .grok/workflows/plan-review.rhai
#   4) resolve-target.sh [arg]
#
# Prints eval-able lines from resolve-target plus:
#   HARNESS=claude|grok
#   WORKFLOW_PATH=...
#
# Exit: 0 ok; non-zero from any gate (branch gate non-zero → do not continue).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(git rev-parse --show-toplevel)"

bash "$REPO/.claude/scripts/enforce-worktree-branch.sh" --preflight

HARNESS="$(
    /opt/homebrew/bin/bash "$REPO/.claude/scripts/detect-agent-harness.sh" --print
)" || {
    echo "Error: detect-agent-harness failed. Set AGENT_HARNESS=claude|grok" >&2
    exit 2
}

case "$HARNESS" in
    claude)
        WORKFLOW_PATH="$REPO/.claude/workflows/plan-review.js"
        ;;
    grok)
        WORKFLOW_PATH="$REPO/.grok/workflows/plan-review.rhai"
        ;;
    *)
        echo "Error: unknown harness '$HARNESS'" >&2
        exit 2
        ;;
esac

if [[ ! -f "$WORKFLOW_PATH" ]]; then
    echo "Error: missing host workflow for harness=$HARNESS: $WORKFLOW_PATH" >&2
    echo "Fail-closed: do not hand-roll plan-review subagents when a port should exist." >&2
    exit 2
fi

# resolve-target (optional plan id)
if [[ $# -gt 0 ]]; then
    eval "$(bash "$SCRIPT_DIR/resolve-target.sh" "$@")"
else
    eval "$(bash "$SCRIPT_DIR/resolve-target.sh")"
fi

printf 'HARNESS=%s\n' "$HARNESS"
printf 'WORKFLOW_PATH=%s\n' "$WORKFLOW_PATH"
# re-emit resolve fields for a single eval of this script
printf 'PLAN=%s\n' "$PLAN"
printf 'PLAN_FILE=%s\n' "$PLAN_FILE"
printf 'PLAN_ABS=%s\n' "$PLAN_ABS"
printf 'RESOLVE_MODE=%s\n' "$RESOLVE_MODE"
