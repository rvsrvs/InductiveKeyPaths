#!/usr/bin/env bash
# when: the issue-triage workflow needs the open kind:bug set as data — enumerate, parse the TSV,
#   read the triage cache, and select what still needs classifying (or, given a list of ids on
#   stdin, select exactly those and report the ones the store does not have).
# usage: issue-triage-enumerate.sh [--all] [--ids-stdin]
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
# issue-triage-enumerate.sh — the whole front half of issue-triage (A5).
#
# WHAT IT REPLACES, in issue-triage.js. An agent told to "return the complete stdout as a string,
# preserving tabs and newlines" (twice — once per mode), a `parseBugTsv` that split it on tabs, a
# second agent told to read `.claude/triage-cache.jsonl` and "return a JSON object mapping id to
# priority", a `hasPriorityLabel` regex, an `extractPriority` regex, a prefix-indexed `allBugMap`
# built to let callers pass short ids, and the two filters over them. Four regexes, two parses
# and a map — none of it judgement, and two of the agent calls existed only to move bytes.
#
# `--all` re-selects every open bug rather than only the untagged ones. `--ids-stdin` reads a
# JSON array of ids on standard input and selects exactly those (mode 2), matching a 7-character
# prefix as well as a full id, and reporting anything the store does not have.
#
# Output — one JSON object:
#   { "mode": 1|2, "bugs": [ {id, shortId, labels, title, priority} … ], "totalCount": n,
#     "selectedCount": n, "alreadyLabeled": n, "notFound": [id…], "notFoundCount": n }
#
# `bugs` is the SELECTED set; `priority` is the bug's current priority ("" when untagged), which
# is what a mode-2 report needs to show old → new. `totalCount` is every open kind:bug.
#
# Exit codes:
#   0 — object printed (any count may be 0)
#   1 — bad arguments, or the bug store could not be read

ALL=false
IDS_STDIN=false
while [[ $# -gt 0 ]]; do
    case "$1" in
        --all)
            ALL=true
            shift
            ;;
        --ids-stdin)
            IDS_STDIN=true
            shift
            ;;
        *)
            echo "issue-triage-enumerate: unknown argument: $1" >&2
            exit 1
            ;;
    esac
done
command -v yq >/dev/null 2>&1 || {
    echo "issue-triage-enumerate: yq is not installed (brew install yq)" >&2
    exit 1
}

requested=()
if [[ "$IDS_STDIN" == true ]]; then
    payload="$(cat)"
    [[ -n "${payload//[[:space:]]/}" ]] || payload='[]'
    while IFS= read -r id; do
        [[ -n "$id" ]] && requested+=("$id")
    done < <(printf '%s' "$payload" | yq -p=json -o=tsv '[.[] | select(. != null) | .] | .[]' 2>/dev/null || true)
fi
mode=1
((${#requested[@]} == 0)) || mode=2

# The cache is a JSONL write-through of decisions made in earlier sessions; a bug named there is
# already triaged even if the label write and this enumerate run overlapped.
cached_priority() {
    harness exec triage-cache-read.sh "$1" 2>/dev/null || true
}

# Columns are id, status, labels, title. The title may itself contain tabs, so it is whatever is
# left after the third — which is why this is a `read` with a trailing field, not a `cut`.
rows=()
total=0
selected=0
already=0
while IFS=$'\t' read -r id status labels title; do
    [[ -n "$id" ]] || continue
    total=$((total + 1))
    priority=""
    for label in ${labels//,/ }; do
        case "$label" in
            priority:P[0-3])
                priority="${label#priority:}"
                break
                ;;
        esac
    done
    tagged=false
    [[ -n "$priority" ]] && tagged=true
    if [[ "$tagged" == false ]] && [[ -n "$(cached_priority "$id")" ]]; then
        tagged=true
    fi
    [[ "$tagged" == true ]] && already=$((already + 1))

    if ((mode == 2)); then
        wanted=false
        for want in "${requested[@]}"; do
            [[ "$id" == "$want" || "${id:0:7}" == "${want:0:7}" ]] && wanted=true && break
        done
        [[ "$wanted" == true ]] || continue
    elif [[ "$ALL" == false && "$tagged" == true ]]; then
        continue
    fi
    selected=$((selected + 1))
    rows+=("$id"$'\t'"${id:0:7}"$'\t'"$status"$'\t'"$labels"$'\t'"$priority"$'\t'"$title")
done < <(harness exec plan-bug-enumerate.sh --kind bug --status open)

# Anything requested that the open set does not hold. Reported rather than silently dropped: a
# caller that named a closed or misspelled id must hear about it.
notfound=()
if ((mode == 2)); then
    for want in "${requested[@]}"; do
        found=false
        for row in ${rows[@]+"${rows[@]}"}; do
            [[ "${row%%$'\t'*}" == "$want"* ]] && found=true && break
        done
        [[ "$found" == true ]] || notfound+=("$want")
    done
fi

ITE_ROWS="$(printf '%s\n' "${rows[@]+"${rows[@]}"}")" \
ITE_NOTFOUND="$(printf '%s\n' "${notfound[@]+"${notfound[@]}"}")" \
ITE_MODE="$mode" ITE_TOTAL="$total" ITE_SELECTED="$selected" ITE_ALREADY="$already" \
    yq -n -o=json \
    '.mode = (strenv(ITE_MODE) | tonumber)
     | .bugs = (strenv(ITE_ROWS) | split("\n") | map(select(. != "")) | map(
         split("\t") | { "id": .[0], "shortId": .[1], "status": .[2],
                         "labels": .[3], "priority": .[4], "title": .[5] }))
     | .totalCount = (strenv(ITE_TOTAL) | tonumber)
     | .selectedCount = (strenv(ITE_SELECTED) | tonumber)
     | .alreadyLabeled = (strenv(ITE_ALREADY) | tonumber)
     | .notFound = (strenv(ITE_NOTFOUND) | split("\n") | map(select(. != "")))
     | .notFoundCount = (.notFound | length)'
