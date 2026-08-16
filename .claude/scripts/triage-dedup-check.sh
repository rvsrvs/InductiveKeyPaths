#!/usr/bin/env bash
# when: you are about to file a new kind:bug entry via issue-create.sh and want to detect
#   near-duplicate titles before filing — set TRIAGE_DEDUP_BUGS_JSON to a JSON array of
#   {id,title} objects to bypass plan-bug-enumerate.sh (useful in tests).
# usage: triage-dedup-check.sh --title <title> [--threshold <0.0–1.0>]
# exits: 0 — no duplicate detected (safe to file); 2 — likely duplicate (use --force-create)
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
# triage-dedup-check.sh — fuzzy jq substring-match dedup gate for kind:bug filing.
#
# Algorithm (Decision D2, Plan 2026-08-09-issue-triage-persistence-design):
#   1. Normalize both titles: lowercase, strip non-alphanumeric, split into word tokens.
#   2. Token-overlap ratio = |tokens(new) ∩ tokens(existing)| / |tokens(new)|
#      (tokens shorter than 3 chars are ignored to reduce stop-word noise).
#   3. If any existing bug exceeds TRIAGE_DEDUP_THRESHOLD (default 0.6), print a
#      diagnostic to stderr and exit 2.
#
# Test hook: set TRIAGE_DEDUP_BUGS_JSON to a JSON array of {"id":"…","title":"…"} objects
# to bypass plan-bug-enumerate.sh — used in hermetic bats tests and CI environments where
# the git-bug store is unavailable.

REPO="$(git rev-parse --show-toplevel)"
ENUMERATE="$REPO/.claude/scripts/plan-bug-enumerate.sh"
THRESHOLD="${TRIAGE_DEDUP_THRESHOLD:-0.6}"
TITLE=""

die() {
    echo "Error: $1" >&2
    exit 1
}

usage_and_exit() {
    sed -n '2,5p' "$0" | sed 's/^# \{0,1\}//'
    exit 1
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --title)
            TITLE="${2:?--title requires a value}"
            shift 2
            ;;
        --threshold)
            THRESHOLD="${2:?--threshold requires a value}"
            shift 2
            ;;
        -h | --help)
            usage_and_exit
            ;;
        *)
            die "unknown argument: $1"
            ;;
    esac
done

[[ -n "$TITLE" ]] || usage_and_exit

# Resolve the open-bug list: test hook, plan-bug-enumerate.sh, or absent (skip check).
bugs_json=""
if [[ -n "${TRIAGE_DEDUP_BUGS_JSON:-}" ]]; then
    bugs_json="$TRIAGE_DEDUP_BUGS_JSON"
elif [[ -x "$ENUMERATE" ]]; then
    open_bugs_raw="$(/opt/homebrew/bin/bash "$ENUMERATE" --kind bug 2>/dev/null)" || true
    if [[ -z "$open_bugs_raw" ]]; then
        exit 0 # no open bugs → no duplicates possible
    fi
    # Convert tab-separated output (id\tstatus\tlabels\ttitle) to JSON array.
    bugs_json="$(printf '%s\n' "$open_bugs_raw" | awk -F'\t' '{
        t = $4
        gsub(/"/, "\\\"", t)
        i = $1
        gsub(/"/, "\\\"", i)
        printf "{\"id\":\"%s\",\"title\":\"%s\"}\n", i, t
    }' | jq -sc '.')"
else
    exit 0 # enumerate script absent (e.g., test environment) → skip check
fi

[[ -n "$bugs_json" ]] || exit 0

# Fuzzy token-overlap match using jq.
MATCH_RESULT="$(jq -rn \
    --arg new_title "$TITLE" \
    --argjson bugs "$bugs_json" \
    --argjson threshold "$THRESHOLD" '
# tokens(s): lowercase, strip non-alphanum, split, drop words shorter than 3 chars
def tokens(s):
    s | ascii_downcase | gsub("[^a-z0-9 ]"; " ") | split(" ") | map(select(length > 2));

# overlap_ratio: fraction of new_toks found in existing_toks
def overlap_ratio(new_toks; existing_toks):
    if (new_toks | length) == 0 then 0
    else
        ([new_toks[] | select(. as $t | existing_toks | any(. == $t))] | length)
        / (new_toks | length)
    end;

tokens($new_title) as $new_toks |
[$bugs[] |
    . as $bug |
    tokens($bug.title) as $existing_toks |
    overlap_ratio($new_toks; $existing_toks) as $ratio |
    if $ratio >= $threshold then
        {match: true, id: $bug.id, title: $bug.title, ratio: $ratio}
    else
        empty
    end
] | sort_by(-.ratio) | .[0] // {match: false}
')"

IS_MATCH="$(printf '%s' "$MATCH_RESULT" | jq -r '.match')"

if [[ "$IS_MATCH" == "true" ]]; then
    DUP_ID="$(printf '%s' "$MATCH_RESULT" | jq -r '.id')"
    DUP_TITLE="$(printf '%s' "$MATCH_RESULT" | jq -r '.title')"
    DUP_RATIO="$(printf '%s' "$MATCH_RESULT" | jq -r '.ratio')"
    printf 'DUPLICATE_DETECTED id=%s ratio=%.2f title="%s"\n' \
        "${DUP_ID:0:7}" "$DUP_RATIO" "$DUP_TITLE" >&2
    exit 2
fi

exit 0
