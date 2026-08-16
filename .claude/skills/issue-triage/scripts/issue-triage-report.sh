#!/usr/bin/env bash
# when: the issue-triage workflow has classified bugs and needs its Markdown report — per-group
#   tables sorted by top priority, or (mode 2) one old→new table, plus the totals line.
# usage: issue-triage-report.sh --mode 1|2 --total N [--newly N] [--write-count N]
#          [--write-errors N] [--date YYYY-MM-DD] < '{"classified":[…],"bugs":[…],"notFound":[…]}'
# portability: any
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
# issue-triage-report.sh — the report assembly (A5).
#
# WHAT IT REPLACES, in issue-triage.js: `buildGroupTable` with its `.slice().sort()` over a
# priority-rank table and its `.replace(/\|/g, '\\|')` pipe-escaping, a `reduce` computing each
# group's top priority, a second sort of the groups by it, a `totals` accumulator, the
# `**Total open:**` summary line built by concatenation, and — the one that gives the game away —
# an AGENT whose entire prompt was "return today's date in YYYY-MM-DD format". A sort, a fold, a
# regex escape and a `date +%F`.
#
# The pipe escaping matters and is easy to lose: a bug title containing `|` breaks the Markdown
# table it lands in, which is how a triage report silently stops rendering.
#
# Input — on stdin, one object:
#   { "classified": [ {component, classified:[{id,title,priority,notes}]} … ],
#     "bugs":       [ {id, shortId, priority, title} … ],   the enumerate set, for old priorities
#     "notFound":   [ id … ] }
# Output — one JSON object:
#   { "report": <markdown>, "P0": n, "P1": n, "P2": n, "P3": n, "classifiedCount": n }
#
# Exit codes:
#   0 — object printed
#   1 — bad arguments, or stdin did not parse

MODE=1
TOTAL=0
NEWLY=0
WRITE_COUNT=""
WRITE_ERRORS=""
DATE=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --mode)
            MODE="${2:?--mode requires a value}"
            shift 2
            ;;
        --total)
            TOTAL="${2:?--total requires a value}"
            shift 2
            ;;
        --newly)
            NEWLY="${2:?--newly requires a value}"
            shift 2
            ;;
        --write-count)
            WRITE_COUNT="${2:?--write-count requires a value}"
            shift 2
            ;;
        --write-errors)
            WRITE_ERRORS="${2:?--write-errors requires a value}"
            shift 2
            ;;
        --date)
            DATE="${2:?--date requires a value}"
            shift 2
            ;;
        *)
            echo "issue-triage-report: unknown argument: $1" >&2
            exit 1
            ;;
    esac
done
case "$MODE" in
    1 | 2) ;;
    *)
        echo "issue-triage-report: --mode must be 1 or 2" >&2
        exit 1
        ;;
esac
command -v yq >/dev/null 2>&1 || {
    echo "issue-triage-report: yq is not installed (brew install yq)" >&2
    exit 1
}
[[ -n "$DATE" ]] || DATE="$(date +%F)"

payload="$(cat)"
[[ -n "${payload//[[:space:]]/}" ]] || payload='{}'

# One flat TSV of every classified bug, joined to its old priority from the enumerate set. Sorting
# happens on the priority column, so P0 leads — in the group tables and in the mode-2 table alike.
# The field separator is US (0x1f), not a tab: tab is an IFS *whitespace* character, so bash
# collapses runs of them and a row with an empty field — an unclassified old priority, a bug with
# no notes — silently loses a column. US is not whitespace, so empty fields survive the read.
SEP=$'\x1f'
export SEP
# shellcheck disable=SC2016  # $bugs, $g and $b are yq variables, not shell expansions.
flat="$(printf '%s' "$payload" | yq -p=json -o=tsv '
    (.bugs // [] | map(select(. != null))) as $bugs
    | [.classified // [] | .[] | select(. != null) | . as $g
        | (.classified // []) | .[] | select(. != null)
        | . as $b
        | {"component": ($g.component // "Uncategorized"),
           "id": $b.id, "title": ($b.title // ""), "priority": ($b.priority // "P3"),
           "notes": ($b.notes // ""),
           "old": ($bugs | map(select(.id == $b.id)) | .[0].priority // "")}]
    | .[] | [.priority, .component, .id, .old, .title, .notes] | join(strenv(SEP))' 2>/dev/null || true)"

# A `|` in a title or a note ends the Markdown cell it is in, so it is escaped here, once.
escape_cell() {
    local text="$1"
    printf '%s' "${text//|/\\|}"
}

declare -A group_top=()
declare -A counts=([P0]=0 [P1]=0 [P2]=0 [P3]=0)
rows_by_group_file="$(mktemp)"
mode2_rows_file="$(mktemp)"
trap 'rm -f "$rows_by_group_file" "$mode2_rows_file"' EXIT

classified_count=0
while IFS="$SEP" read -r priority component id old title notes; do
    [[ -n "$id" ]] || continue
    classified_count=$((classified_count + 1))
    [[ -n "${counts[$priority]+x}" ]] && counts[$priority]=$((counts[$priority] + 1))
    short="${id:0:7}"
    printf '%s\t%s\t| %s | %s | %s | %s |\n' \
        "$component" "$priority" "$short" "$(escape_cell "$title")" "$priority" \
        "$(escape_cell "$notes")" >>"$rows_by_group_file"
    printf '%s\t| %s | %s | %s | %s | %s |\n' \
        "$priority" "$short" "$(escape_cell "$title")" "${old:-—}" "$priority" \
        "$(escape_cell "$notes")" >>"$mode2_rows_file"
    # A group's rank is its best bug's — which is what put the P0 component first in the old JS.
    current="${group_top[$component]:-P9}"
    [[ "$priority" < "$current" ]] && group_top[$component]="$priority"
done <<<"$flat"

if ((MODE == 2)); then
    notfound="$(printf '%s' "$payload" | yq -p=json -o=tsv '.notFound // [] | .[]' 2>/dev/null || true)"
    body="## Bug Re-Triage (Mode 2)"$'\n\n'
    body+="| ID | Title | Old Priority | New Priority | Notes |"$'\n'
    body+="|---|---|---|---|---|"$'\n'
    body+="$(sort "$mode2_rows_file" | cut -f2-)"$'\n'
    if [[ -n "${notfound//[[:space:]]/}" ]]; then
        body+=$'\n'"**Warning:** requested ID(s) not found in the store: "
        body+="$(printf '%s' "$notfound" | tr '\n' ' ')"$'\n'
    fi
    body+=$'\n'"**Re-triaged:** ${WRITE_COUNT:-0} of ${classified_count} bug(s) updated"
    body+="  |  ${WRITE_ERRORS:-0} error(s) skipped"
else
    body="## Bug Triage — ${DATE}"$'\n'
    # Groups in best-bug-first order; within a group, P0 first.
    while IFS= read -r component; do
        [[ -n "$component" ]] || continue
        body+=$'\n'"### ${component}"$'\n\n'
        body+="| ID | Title | Priority | Notes |"$'\n'
        body+="|---|---|---|---|"$'\n'
        body+="$(grep -F "$component"$'\t' "$rows_by_group_file" | sort -t$'\t' -k2,2 | cut -f3-)"$'\n'
    done < <(for component in "${!group_top[@]}"; do
        printf '%s\t%s\n' "${group_top[$component]}" "$component"
    done | sort | cut -f2-)
    body+=$'\n'"---"$'\n\n'
    body+="**Total open:** ${TOTAL}  |  **Newly labeled:** ${NEWLY}"
    body+="  |  P0: ${counts[P0]}  |  P1: ${counts[P1]}  |  P2: ${counts[P2]}  |  P3: ${counts[P3]}"
fi

ITR_REPORT="$body" ITR_P0="${counts[P0]}" ITR_P1="${counts[P1]}" ITR_P2="${counts[P2]}" \
    ITR_P3="${counts[P3]}" ITR_COUNT="$classified_count" \
    yq -n -o=json \
    '.report = strenv(ITR_REPORT)
     | .P0 = (strenv(ITR_P0) | tonumber)
     | .P1 = (strenv(ITR_P1) | tonumber)
     | .P2 = (strenv(ITR_P2) | tonumber)
     | .P3 = (strenv(ITR_P3) | tonumber)
     | .classifiedCount = (strenv(ITR_COUNT) | tonumber)'
