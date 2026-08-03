#!/opt/homebrew/bin/bash
# Generate a focused skill invocation graph for one skill (transitive callees).
# Writes .claude/skills/<SKILL>/graph.{mmd,md,png}, then prints graph-stale status.
#
# Usage: generate-focus-graph.sh SKILL_NAME|PATH
#
# Deterministic replacement for the agent-authored BFS + Mermaid + mmdc loop used by
# skill-review post-review and skill-graph --focus local graphs.
set -euo pipefail

arg=${1:?Usage: generate-focus-graph.sh SKILL_NAME|PATH}
arg=${arg%/}
[[ "$arg" == *.md ]] && arg=${arg%/*}
SKILL=${arg##*/}

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO=$(git rev-parse --show-toplevel)
SKILLS_DIR="$REPO/.claude/skills"
SKILL_DIR="$SKILLS_DIR/$SKILL"
CATEGORIES="$SCRIPT_DIR/../references/categories.md"
mkdir -p "$SKILL_DIR/assets"
STEM="$SKILL_DIR/assets/graph"
FIND_EDGES="$SCRIPT_DIR/find-edges.sh"
GRAPH_STALE="$SCRIPT_DIR/graph-stale.sh"

if [[ ! -f "$SKILL_DIR/SKILL.md" ]]; then
    echo "ERROR: SKILL.md not found for '$SKILL' at $SKILL_DIR" >&2
    exit 1
fi
if [[ ! -f "$CATEGORIES" ]]; then
    echo "ERROR: categories.md not found at $CATEGORIES" >&2
    exit 1
fi

title_case() {
    # plan-create -> Plan Create
    local s=$1
    local out=""
    local w
    s=${s//-/ }
    for w in $s; do
        out+="${out:+ }${w^}"
    done
    printf '%s' "$out"
}

# category[skill]=plan|phase|gitpr|review|orch|util
declare -A category=()
cur_cat=""
while IFS= read -r line; do
    if [[ "$line" =~ ^##[[:space:]]+([a-z]+)[[:space:]] ]]; then
        cur_cat=${BASH_REMATCH[1]}
        continue
    fi
    if [[ -n "$cur_cat" && "$line" =~ ^\|[[:space:]]*([a-z0-9][a-z0-9-]*)[[:space:]]*\| ]]; then
        skill_name=${BASH_REMATCH[1]}
        [[ "$skill_name" == "Skill" ]] && continue
        category["$skill_name"]=$cur_cat
    fi
done <"$CATEGORIES"

tmp_edges=$(mktemp)
tmp_reach=$(mktemp)
tmp_focus=$(mktemp)
cleanup() { rm -f "$tmp_edges" "$tmp_reach" "$tmp_focus"; }
trap cleanup EXIT

/opt/homebrew/bin/bash "$FIND_EDGES" >"$tmp_edges"

# BFS: reachable skills from SKILL (including SKILL).
printf '%s\n' "$SKILL" >"$tmp_reach"
changed=1
while [[ $changed -eq 1 ]]; do
    changed=0
    while IFS= read -r line; do
        [[ -z "$line" ]] && continue
        src=${line%% --> *}
        dst=${line##* --> }
        if grep -qxF "$src" "$tmp_reach" && ! grep -qxF "$dst" "$tmp_reach"; then
            printf '%s\n' "$dst" >>"$tmp_reach"
            changed=1
        fi
    done <"$tmp_edges"
done

# Focus edges: source in reachable set.
: >"$tmp_focus"
while IFS= read -r line; do
    [[ -z "$line" ]] && continue
    src=${line%% --> *}
    if grep -qxF "$src" "$tmp_reach"; then
        printf '%s\n' "$line" >>"$tmp_focus"
    fi
done <"$tmp_edges"

node_count=$(wc -l <"$tmp_reach" | tr -d ' ')
edge_count=$(wc -l <"$tmp_focus" | tr -d ' ')

# Emit Mermaid body (shared by .mmd and fenced .md).
{
    echo "flowchart LR"
    while IFS= read -r node; do
        [[ -z "$node" ]] && continue
        cat_name=${category[$node]:-util}
        label=$(title_case "$node")
        printf '    %s["%s"]:::%s\n' "$node" "$label" "$cat_name"
    done <"$tmp_reach"
    echo
    while IFS= read -r line; do
        [[ -z "$line" ]] && continue
        printf '    %s\n' "$line"
    done <"$tmp_focus"
    echo
    cat <<'EOF'
    classDef plan    fill:#dbeafe,stroke:#3b82f6,color:#1e3a5f
    classDef phase   fill:#dcfce7,stroke:#22c55e,color:#14532d
    classDef gitpr   fill:#fef9c3,stroke:#eab308,color:#713f12
    classDef review  fill:#fce7f3,stroke:#ec4899,color:#831843
    classDef orch    fill:#ede9fe,stroke:#8b5cf6,color:#4c1d95
    classDef util    fill:#f1f5f9,stroke:#94a3b8,color:#1e293b
EOF
    printf '    style %s stroke-width:3px\n' "$SKILL"
} >"$STEM.mmd"

{
    echo "# Skill Invocation Graph"
    echo
    echo "Focused subgraph reachable from \`$SKILL\` (invocations + transitive callees)."
    echo
    echo '```mermaid'
    cat "$STEM.mmd"
    echo '```'
} >"$STEM.md"

if command -v mmdc &>/dev/null; then
    mmdc -i "$STEM.mmd" -o "$STEM.png" -b transparent
else
    npx -y @mermaid-js/mermaid-cli@latest -i "$STEM.mmd" -o "$STEM.png" -b transparent
fi

status=$(/opt/homebrew/bin/bash "$GRAPH_STALE" "$SKILL")
echo "FOCUS=$SKILL"
echo "NODES=$node_count"
echo "EDGES=$edge_count"
echo "STEM=$STEM"
echo "STALE_STATUS=$status"
if [[ "$status" != "CURRENT" ]]; then
    echo "WARNING: graph-stale reports $status after generate" >&2
    exit 1
fi
echo "CURRENT"
