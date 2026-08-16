#!/usr/bin/env bash
# Verify skill-review rule families stay in lockstep across:
#   1. references/rules/<key>.md  — one file per rule family key
#   2. skill-review.js            — RULE_FAMILIES[].key values
#   3. skill-review.rhai          — RULE_FAMILIES[].key values
#
# Usage: check-rule-families-sync.sh
# Exit 0 when all three sources are in lockstep; 1 on mismatch or missing files.
# Re-exec under bash 5+ if PATH resolved an older bash (hooks/MCP can carry a stripped PATH).
if ((BASH_VERSINFO[0] < 5)); then
    # shellcheck disable=SC2016  # ${BASH_VERSINFO[0]} expands in the probed shell, not here.
    for _b in $(command -v -a bash 2>/dev/null) /opt/homebrew/bin/bash /usr/local/bin/bash; do
        [ -x "$_b" ] || continue
        _v=$("$_b" -c 'echo ${BASH_VERSINFO[0]}' 2>/dev/null) || continue
        [ "${_v:-0}" -ge 5 ] && exec "$_b" "$0" "$@"
    done
    echo "requires bash 5+ (found $BASH_VERSION; none on PATH or either Homebrew prefix)" >&2
    exit 78
fi
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RULES_DIR="${SCRIPT_DIR}/../references/rules"
JS="${SCRIPT_DIR}/../../../workflows/skill-review.js"
RHAI="${SCRIPT_DIR}/../../../../.grok/workflows/skill-review.rhai"

for f in "$JS" "$RHAI"; do
	if [[ ! -f "$f" ]]; then
		echo "ERROR: missing $f" >&2
		exit 1
	fi
done

if [[ ! -d "$RULES_DIR" ]]; then
	echo "ERROR: missing rules directory $RULES_DIR" >&2
	exit 1
fi

tmp_js_keys=$(mktemp)
tmp_js_keys_sorted=$(mktemp)
tmp_rhai_keys_sorted=$(mktemp)
tmp_files_sorted=$(mktemp)
cleanup() {
	rm -f "$tmp_js_keys" "$tmp_js_keys_sorted" \
		"$tmp_rhai_keys_sorted" "$tmp_files_sorted"
}
trap cleanup EXIT

# JS: extract key: '...' values inside RULE_FAMILIES = [ ... ] array
sed -n '/const RULE_FAMILIES = \[/,/^]/p' "$JS" |
	grep -E "key:[[:space:]]*'" |
	sed -E "s/.*key:[[:space:]]*'([^']+)'.*/\1/" >"$tmp_js_keys"
sort "$tmp_js_keys" >"$tmp_js_keys_sorted"

# Rhai: extract key: "..." values inside RULE_FAMILIES = [ ... ] block
sed -n '/let RULE_FAMILIES = \[/,/^\]/p' "$RHAI" |
	grep -E 'key:[[:space:]]*"' |
	sed -E 's/.*key:[[:space:]]*"([^"]+)".*/\1/' |
	sort >"$tmp_rhai_keys_sorted"

# Rule files: collect *.md filenames (stems) in sorted order
while IFS= read -r -d '' f; do
	basename "$f" .md
done < <(find "$RULES_DIR" -maxdepth 1 -name '*.md' -print0) |
	sort >"$tmp_files_sorted"

fail=0

# Check JS keys match rule files (set equality, sorted)
if ! cmp -s "$tmp_js_keys_sorted" "$tmp_files_sorted"; then
	echo "MISMATCH: skill-review.js keys vs references/rules/ files" >&2
	echo "=== JS keys (sorted) ===" >&2
	cat "$tmp_js_keys_sorted" >&2
	echo "=== rule files (sorted) ===" >&2
	cat "$tmp_files_sorted" >&2
	fail=1
fi

# Check rhai keys match JS keys (set equality, sorted)
if ! cmp -s "$tmp_js_keys_sorted" "$tmp_rhai_keys_sorted"; then
	echo "MISMATCH: skill-review.js keys vs skill-review.rhai keys" >&2
	diff -u "$tmp_js_keys_sorted" "$tmp_rhai_keys_sorted" >&2 || true
	fail=1
fi

if [[ $fail -ne 0 ]]; then
	echo "FAIL: rule families out of sync" >&2
	exit 1
fi

n=$(wc -l <"$tmp_js_keys" | tr -d ' ')
echo "OK: $n rule files in lockstep"
