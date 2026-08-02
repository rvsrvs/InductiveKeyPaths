#!/opt/homebrew/bin/bash
# when: plan-review workflow finished and you must print a stable verdict table from
#   result.json or a Grok/Claude journal.jsonl without hand-scraping JSON.
# usage: format-result.sh --json <file> | --journal <file> | --stdin
# approved: yes
#
# Accepts a plan-review result object:
#   { status, verdict, findings[{priority,item,location}], designConcerns[{item,rationale}], plan?, planFile? }
#
# From --journal: uses the last journal record whose result.output.verdict is set
# (synthesizer), wrapping it as status=COMPLETE.
#
# Prints markdown suitable for the skill report. Exit 0 on success; 1 bad args;
# 2 missing/unreadable input or no verdict found.

set -euo pipefail

usage() {
    echo "Usage: format-result.sh --json <file> | --journal <file> | --stdin" >&2
    exit 1
}

MODE=""
FILE=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --json)
            MODE=json
            FILE="${2:-}"
            shift 2
            ;;
        --journal)
            MODE=journal
            FILE="${2:-}"
            shift 2
            ;;
        --stdin)
            MODE=stdin
            shift
            ;;
        -h | --help) usage ;;
        *)
            echo "Error: unknown arg: $1" >&2
            usage
            ;;
    esac
done

[[ -n "$MODE" ]] || usage

if ! command -v jq >/dev/null 2>&1; then
    echo "Error: jq is required for format-result.sh" >&2
    exit 2
fi

JSON_TEXT=""
case "$MODE" in
    json)
        [[ -n "$FILE" && -f "$FILE" ]] || {
            echo "Error: --json file missing: ${FILE:-}" >&2
            exit 2
        }
        JSON_TEXT="$(cat "$FILE")"
        ;;
    stdin)
        JSON_TEXT="$(cat)"
        ;;
    journal)
        [[ -n "$FILE" && -f "$FILE" ]] || {
            echo "Error: --journal file missing: ${FILE:-}" >&2
            exit 2
        }
        # Last line with result.output.verdict
        JSON_TEXT="$(
            jq -cs '
              [ .[]
                | select(.result.output.verdict != null)
                | .result.output
                | {
                    status: "COMPLETE",
                    verdict: .verdict,
                    findings: (.findings // []),
                    designConcerns: (.designConcerns // []),
                    plan: .plan,
                    planFile: .planFile
                  }
              ]
              | if length == 0 then empty else .[-1] end
            ' "$FILE"
        )" || true
        if [[ -z "$JSON_TEXT" ]]; then
            echo "Error: no synth verdict in journal: $FILE" >&2
            exit 2
        fi
        ;;
esac

# Validate shape
if ! echo "$JSON_TEXT" | jq -e '.verdict' >/dev/null 2>&1; then
    echo "Error: input JSON has no .verdict" >&2
    exit 2
fi

verdict="$(echo "$JSON_TEXT" | jq -r '.verdict')"
status="$(echo "$JSON_TEXT" | jq -r '.status // "COMPLETE"')"
plan="$(echo "$JSON_TEXT" | jq -r '.plan // empty')"
plan_file="$(echo "$JSON_TEXT" | jq -r '.planFile // empty')"

echo "## Plan-review result"
echo
echo "- **Status:** \`$status\`"
echo "- **Verdict:** **$verdict**"
[[ -n "$plan" ]] && echo "- **Plan:** \`$plan\`"
[[ -n "$plan_file" ]] && echo "- **Plan file:** \`$plan_file\`"
echo

# Stable priority order
ordered=("Must fix" "Should fix" "Informational")
has_any=0
for p in "${ordered[@]}"; do
    count="$(echo "$JSON_TEXT" | jq --arg p "$p" '[.findings[]? | select(.priority==$p)] | length')"
    [[ "$count" -gt 0 ]] || continue
    has_any=1
    echo "### $p"
    echo
    echo "| Item | Location |"
    echo "|---|---|"
    echo "$JSON_TEXT" | jq -r --arg p "$p" '
      .findings[]? | select(.priority==$p)
      | "| \(.item | gsub("\n"; " ") | gsub("\\|"; "\\\\|")) | \(.location | gsub("\n"; " ") | gsub("\\|"; "\\\\|")) |"
    '
    echo
done

if [[ "$has_any" -eq 0 ]]; then
    echo "No findings — plan conforms to all requirements."
    echo
fi

# designConcerns
dc_n="$(echo "$JSON_TEXT" | jq '[.designConcerns[]?] | length')"
if [[ "$dc_n" -gt 0 ]]; then
    echo "### Design concerns"
    echo
    echo "$JSON_TEXT" | jq -r '
      .designConcerns[]?
      | "- **\(.item | gsub("\n"; " "))** — \(.rationale | gsub("\n"; " "))"
    '
    echo
fi

# Machine summary line for agents
must_n="$(echo "$JSON_TEXT" | jq '[.findings[]? | select(.priority=="Must fix")] | length')"
should_n="$(echo "$JSON_TEXT" | jq '[.findings[]? | select(.priority=="Should fix")] | length')"
echo "SUMMARY status=$status verdict=$(printf '%s' "$verdict" | tr ' ' '_') must=$must_n should=$should_n design=$dc_n"
