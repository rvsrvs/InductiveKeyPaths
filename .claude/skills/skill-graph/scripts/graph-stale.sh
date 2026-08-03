#!/opt/homebrew/bin/bash
# Check whether a skill's local graph.mmd is current.
# Prints one of: MISSING | STALE:<reason> | CURRENT
#
# A graph is stale when the skill's own SKILL.md or any skill it directly
# invokes has been modified since graph.mmd was last written.
#
# The argument is either a bare skill name or a path to the skill directory or
# its SKILL.md; the skill name is derived here so callers pass through whatever
# they hold.
set -euo pipefail

arg=${1:?Usage: graph-stale.sh SKILL_NAME|PATH}
arg=${arg%/}                          # drop any trailing slash
[[ "$arg" == *.md ]] && arg=${arg%/*} # drop a trailing /SKILL.md filename
SKILL=${arg##*/}                      # remaining basename is the skill name
REPO=$(git rev-parse --show-toplevel)
GRAPH_FILE="$REPO/.claude/skills/$SKILL/assets/graph.mmd"

if [[ ! -f "$GRAPH_FILE" ]]; then
    echo "MISSING"
    exit 0
fi

# Skill's own SKILL.md newer than graph?
skill_md="$REPO/.claude/skills/$SKILL/SKILL.md"
if [[ -f "$skill_md" ]] && [[ "$skill_md" -nt "$GRAPH_FILE" ]]; then
    echo "STALE:$SKILL (own SKILL.md)"
    exit 0
fi

# Any directly invoked skill newer than graph?
while IFS= read -r line; do
    target=$(awk '{print $3}' <<<"$line")
    target_md="$REPO/.claude/skills/$target/SKILL.md"
    if [[ -f "$target_md" ]] && [[ "$target_md" -nt "$GRAPH_FILE" ]]; then
        echo "STALE:$target"
        exit 0
    fi
done < <(/opt/homebrew/bin/bash "$REPO/.claude/skills/skill-graph/scripts/find-edges.sh" 2>/dev/null |
    grep "^${SKILL} --> " || true)

echo "CURRENT"
