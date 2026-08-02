#!/opt/homebrew/bin/bash
# when: plan-review workflow returned a status object and you must persist it as
#   result.json for format-result.sh --json (instead of scraping journal.jsonl).
# usage: write-result.sh <path/to/result.json>   # JSON on stdin
# approved: yes
#
# Validates .verdict exists, pretty-prints JSON, writes path. Exit 0/1/2.

set -euo pipefail

OUT="${1:-}"
if [[ -z "$OUT" ]]; then
    echo "Usage: write-result.sh <path/to/result.json>  # JSON on stdin" >&2
    exit 1
fi

if ! command -v jq >/dev/null 2>&1; then
    echo "Error: jq required" >&2
    exit 2
fi

TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT
cat >"$TMP"

if ! jq -e '.verdict' "$TMP" >/dev/null 2>&1; then
    echo "Error: stdin JSON missing .verdict" >&2
    exit 2
fi

# Ensure status default
jq '.status = (.status // "COMPLETE")
  | .findings = (.findings // [])
  | .designConcerns = (.designConcerns // [])' "$TMP" >"${TMP}.out"

mkdir -p "$(dirname "$OUT")"
mv "${TMP}.out" "$OUT"
echo "WROTE=$OUT"
