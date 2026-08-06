#!/opt/homebrew/bin/bash
# when: gathering session-refine synthesis context — learnings, recurrence tags, memory index, and skill descriptions before invoking the session-refine synthesis agent
# usage: bash .claude/skills/session-refine/scripts/session-refine-context.sh
# approved: no
#
# session-refine-context.sh — Gather persistent record and recurrence signal for synthesis agent.
#
# Emits four labelled sections to stdout:
#   === LEARNINGS ===         full learnings.md content with line numbers
#   === RECURRENCE TABLE ===  tag counts from learnings.md, each line prefixed RECURRING or NEW
#   === MEMORY INDEX ===      full memory/MEMORY.md content
#   === SKILL DESCRIPTIONS === one line per skill: <skill-name>: <description value>
#
# Reads from the project root derived from this script's location.
# Test overrides: set LEARNINGS_OVERRIDE, MEMORY_OVERRIDE, SKILLS_OVERRIDE env vars.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# Script lives at .claude/skills/session-refine/scripts/ — root is four levels up
ROOT="$(cd "$SCRIPT_DIR/../../../.." && pwd)"

# Allow test overrides via environment variables
LEARNINGS="${LEARNINGS_OVERRIDE:-$ROOT/.claude/learnings.md}"
MEMORY="${MEMORY_OVERRIDE:-$ROOT/memory/MEMORY.md}"
SKILLS_DIR="${SKILLS_OVERRIDE:-$ROOT/.claude/skills}"

# --- LEARNINGS section ---
echo "=== LEARNINGS ==="
if [[ -f "$LEARNINGS" ]]; then
    cat -n "$LEARNINGS"
else
    echo "(learnings.md not found)"
fi
echo ""

# --- RECURRENCE TABLE section ---
echo "=== RECURRENCE TABLE ==="
if [[ -f "$LEARNINGS" ]]; then
    # Extract all bracketed tags, count occurrences, sort descending
    grep -oE '\[[^]]+\]' "$LEARNINGS" | sort | uniq -c | sort -rn | while IFS= read -r line; do
        # line format: "   N [tag]"
        count="$(echo "$line" | awk '{print $1}')"
        tag="$(echo "$line" | awk '{$1=""; print $0}' | xargs)"
        if [[ "$count" -ge 2 ]]; then
            echo "RECURRING $count $tag"
        else
            echo "NEW $count $tag"
        fi
    done || true
else
    echo "(no learnings.md — recurrence table empty)"
fi
echo ""

# --- MEMORY INDEX section ---
echo "=== MEMORY INDEX ==="
if [[ -f "$MEMORY" ]]; then
    cat "$MEMORY"
else
    echo "(memory/MEMORY.md not found)"
fi
echo ""

# --- SKILL DESCRIPTIONS section ---
echo "=== SKILL DESCRIPTIONS ==="
found=0
if [[ -d "$SKILLS_DIR" ]]; then
    for skill_md in "$SKILLS_DIR"/*/SKILL.md; do
        [[ -e "$skill_md" ]] || continue
        skill_name="$(basename "$(dirname "$skill_md")")"
        # Extract the first 'description:' line from the YAML front-matter
        desc="$(grep -m1 '^description:' "$skill_md" 2>/dev/null | sed 's/^description:[[:space:]]*//' || true)"
        if [[ -n "$desc" ]]; then
            echo "$skill_name: $desc"
        else
            echo "$skill_name: (no description)"
        fi
        found=1
    done
fi
if [[ "$found" -eq 0 ]]; then
    echo "(no SKILL.md files found)"
fi
