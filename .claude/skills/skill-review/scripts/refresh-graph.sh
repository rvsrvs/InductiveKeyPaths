#!/opt/homebrew/bin/bash
# Refresh the local invocation graph for a skill if stale.
# Accepts a bare skill name or a path to the skill directory or its SKILL.md.
set -euo pipefail

arg=${1:?Usage: refresh-graph.sh SKILL_NAME|PATH}
REPO=$(git rev-parse --show-toplevel)

STALE=$(/opt/homebrew/bin/bash "$REPO/.claude/skills/skill-graph/scripts/graph-stale.sh" "$arg")
if [[ "$STALE" == "CURRENT" ]]; then
    echo "✅ Local graph is current — no refresh needed."
else
    /opt/homebrew/bin/bash "$REPO/.claude/skills/skill-graph/scripts/generate-focus-graph.sh" "$arg"
    echo "🔄 Local graph regenerated (was: $STALE)"
fi
