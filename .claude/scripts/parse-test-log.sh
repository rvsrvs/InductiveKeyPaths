#!/usr/bin/env bash
# when: you have an Xcode or swift test log and need KEY=value totals without scraping MCP
# usage: parse-test-log.sh [log-file]   (no args → stdin)
# approved: yes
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

input=""
if [[ $# -gt 0 ]]; then
    [[ -f "$1" ]] || {
        echo "ERROR: cannot read log: $1" >&2
        exit 1
    }
    input="$1"
fi

text=""
if [[ -n "$input" ]]; then
    text="$(cat "$input")"
else
    text="$(cat)"
fi

total=0
passed=0
failed=0
skipped=0
format="unknown"

if grep -qE 'Executed [0-9]+ tests?, with [0-9]+ failures' <<<"$text"; then
    format="old-xcode"
    line="$(grep -E 'Executed [0-9]+ tests?, with [0-9]+ failures' <<<"$text" | tail -1)"
    total="$(sed -E 's/.*Executed ([0-9]+) tests?.*/\1/' <<<"$line")"
    failed="$(sed -E 's/.*with ([0-9]+) failures.*/\1/' <<<"$line")"
    passed=$((total - failed))
elif grep -qE "^Test case '.*' (passed|failed) on " <<<"$text"; then
    format="new-xcode"
    passed="$(grep -cE "^Test case '.*' passed on " <<<"$text" || true)"
    failed="$(grep -cE "^Test case '.*' failed on " <<<"$text" || true)"
    total=$((passed + failed))
elif grep -qE '^(✔|✘|✓|✗)' <<<"$text" || grep -q 'Test run started' <<<"$text"; then
    format="swift-test"
    passed="$(grep -cE '^(✔|✓)' <<<"$text" || true)"
    failed="$(grep -cE '^(✘|✗)' <<<"$text" || true)"
    total=$((passed + failed))
fi

printf 'TESTS_TOTAL=%s\n' "$total"
printf 'TESTS_PASSED=%s\n' "$passed"
printf 'TESTS_FAILED=%s\n' "$failed"
printf 'TESTS_SKIPPED=%s\n' "$skipped"
printf 'FORMAT=%s\n' "$format"
exit 0
