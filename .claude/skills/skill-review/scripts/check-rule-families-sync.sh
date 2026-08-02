#!/opt/homebrew/bin/bash
# Verify deep skill-review rule families stay in lockstep across:
#   1. criteria.md  — ## rule-family headings (excluding meta/verdict)
#   2. skill-review.js — RULE_FAMILIES[].title
#   3. skill-review.rhai — rules[] strings
#
# Usage: check-rule-families-sync.sh
# Exit 0 when all three ordered lists match; 1 on mismatch or missing files.
set -euo pipefail

REPO=$(git rev-parse --show-toplevel)
CRITERIA="$REPO/.claude/skills/skill-review/references/criteria.md"
JS="$REPO/.claude/workflows/skill-review.js"
RHAI="$REPO/.grok/workflows/skill-review.rhai"

for f in "$CRITERIA" "$JS" "$RHAI"; do
    if [[ ! -f "$f" ]]; then
        echo "ERROR: missing $f" >&2
        exit 1
    fi
done

# Meta / non-rule ## sections in criteria.md (not deep-agent families).
is_meta_heading() {
    case "$1" in
        "Two vocabularies — do not conflate") return 0 ;;
        "Standard references to load first") return 0 ;;
        "Deterministic signals first") return 0 ;;
        "Verdict and recommendation table") return 0 ;;
        *) return 1 ;;
    esac
}

tmp_c=$(mktemp)
tmp_j=$(mktemp)
tmp_r=$(mktemp)
cleanup() { rm -f "$tmp_c" "$tmp_j" "$tmp_r"; }
trap cleanup EXIT

while IFS= read -r line; do
    [[ "$line" =~ ^##[[:space:]]+(.*)$ ]] || continue
    title=${BASH_REMATCH[1]}
    title=${title//$'\r'/}
    if is_meta_heading "$title"; then
        continue
    fi
    printf '%s\n' "$title" >>"$tmp_c"
done <"$CRITERIA"

# JS: title: '...' only inside the RULE_FAMILIES = [ ... ] array (not meta.phases).
sed -n '/const RULE_FAMILIES = \[/,/^]/p' "$JS" |
    grep -E "title:[[:space:]]*'" |
    sed -E "s/.*title:[[:space:]]*'([^']+)'.*/\1/" >"$tmp_j"

# Rhai: quoted strings inside the rules = [ ... ] block only (BSD-awk safe).
sed -n '/let rules = \[/,/\]/p' "$RHAI" | grep -oE '"[^"]+"' | tr -d '"' >"$tmp_r"

echo "=== criteria.md rule ## headings ==="
cat "$tmp_c"
echo "=== skill-review.js RULE_FAMILIES titles ==="
cat "$tmp_j"
echo "=== skill-review.rhai rules ==="
cat "$tmp_r"

fail=0
if ! cmp -s "$tmp_c" "$tmp_j"; then
    echo "MISMATCH: criteria.md vs skill-review.js" >&2
    diff -u "$tmp_c" "$tmp_j" >&2 || true
    fail=1
fi
if ! cmp -s "$tmp_j" "$tmp_r"; then
    echo "MISMATCH: skill-review.js vs skill-review.rhai" >&2
    diff -u "$tmp_j" "$tmp_r" >&2 || true
    fail=1
fi

if [[ $fail -ne 0 ]]; then
    echo "FAIL: rule families out of sync" >&2
    exit 1
fi

n=$(wc -l <"$tmp_c" | tr -d ' ')
echo "OK: $n rule families in lockstep (criteria.md = .js = .rhai)"
