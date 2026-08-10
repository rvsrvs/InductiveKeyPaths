#!/opt/homebrew/bin/bash
# when: you want to scan session commits for LLM-as-script anti-patterns — agent dispatches
#   whose task description is fully deterministic (no reasoning required) — and surface
#   candidates for replacement with a script or brew CLI call. Invoked by /session-audit Step 5.
# usage: detect-deterministic-llm.sh
# portability: any
# approved: yes
# Scan session commits for LLM-as-script anti-patterns in agent-task descriptions.
# Emits COULD_BE_SCRIPTED findings in KEY=VALUE format, one block per finding.
# Reads commits on the current branch since divergence from origin/master.
#
# Three patterns detected:
#   1. DETERMINISTIC_PROMPT — commit text has deterministic-task language, no judgment keywords.
#   2. IDENTICAL_SCHEMA     — a KEY= prefix repeats across multiple commit bodies (for-loop signal).
#   3. THRESHOLD_COMPARISON — commit text describes a number-vs-threshold verdict, no judgment.
set -euo pipefail

REPO=$(git rev-parse --show-toplevel)

DET_PAT='check if|count the|count how|list all|list the|verify that|verify whether|output the|find all|compare .* to|report if|return yes[./]no|return true[./]false|\bmatches\b|\bdoes not match\b|\bequals\b|is empty|is non-empty'
JUDGE_PAT='weigh|assess|decide whether|interpret|evaluate|review for quality|determine which|choose between'
THRESH_PAT='threshold|compare.*[0-9]|[0-9].*threshold|exceed.*[0-9]|[0-9].*exceed|\bgreater than\b|\bless than\b'

count=0

emit() {
    local pattern=$1 context=$2 suggestion=$3
    echo "COULD_BE_SCRIPTED_PATTERN=$pattern"
    # Truncate context to 120 chars for readability.
    echo "COULD_BE_SCRIPTED_CONTEXT=${context:0:120}"
    echo "COULD_BE_SCRIPTED_SUGGESTION=$suggestion"
    echo "---"
    count=$((count + 1))
}

# 1. Deterministic-only language in commit subjects and bodies.
while IFS= read -r line; do
    [[ -z "$line" ]] && continue
    if echo "$line" | grep -qiE "$DET_PAT" && ! echo "$line" | grep -qiE "$JUDGE_PAT"; then
        emit "DETERMINISTIC_PROMPT" "$line" "Replace agent dispatch with a script or brew CLI call"
    fi
done < <(git -C "$REPO" log --format='%s%n%b' origin/master..HEAD 2>/dev/null || true)

# 2. Repeated KEY= prefixes across commit bodies — structurally identical outputs signal a loop.
kv_dupes=$(git -C "$REPO" log --format='%b' origin/master..HEAD 2>/dev/null |
    grep -oE '^[A-Z][A-Z0-9_]+=' | sed 's/=$//' | sort | uniq -d || true)
while IFS= read -r key; do
    [[ -z "$key" ]] && continue
    emit "IDENTICAL_SCHEMA" \
        "Key '$key' appears in multiple agent outputs — possible for-loop over identical inputs" \
        "Loop over inputs in a script instead of dispatching multiple agents"
done <<<"$kv_dupes"

# 3. Threshold-comparison verdicts in commit text.
while IFS= read -r line; do
    [[ -z "$line" ]] && continue
    if echo "$line" | grep -qiE "$THRESH_PAT" && ! echo "$line" | grep -qiE "$JUDGE_PAT"; then
        emit "THRESHOLD_COMPARISON" "$line" "Extract predicate logic to a script with an integer comparison"
    fi
done < <(git -C "$REPO" log --format='%s%n%b' origin/master..HEAD 2>/dev/null || true)

if [[ $count -eq 0 ]]; then
    echo "COULD_BE_SCRIPTED=none"
else
    echo "COULD_BE_SCRIPTED=$count"
fi
