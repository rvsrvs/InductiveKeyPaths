#!/usr/bin/env bash
# when: the plan-implement workflow has a plan's phase list and its completion trace and must
#   decide which phases still have to run — normalize both id spellings, subtract the complete
#   ones, and (optionally) stop at --end-phase.
# usage: plan-implement-remaining.sh [--end-phase <id>] < '{"completedPhases":[…],"phases":[…]}'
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
# plan-implement-remaining.sh — which phases still have to run (A5).
#
# WHAT IT REPLACES, in plan-implement.js: `normalizeId` with its `/` split and its
# `/^phase-(.+)$/` match, the `Set` of completed ids, the `.filter` against it, and `cmpId` — a
# dotted-ordinal comparator that split both sides on `.`, mapped to Number and walked them in
# lockstep. A regex, a set, a filter and a comparator, all over ids two AGENTS produced in two
# spellings.
#
# THE TWO SPELLINGS ARE THE WHOLE PROBLEM. One agent reads the checklist marks and reports which
# phases are complete; another parses the phase headers. They disagree about form — "2.12/1" for
# "1", "phase-0" for "0" — and a mismatch does not fail, it silently re-runs a finished phase or
# skips an unfinished one. Normalizing in one place, once, is why this is a script.
#
# Input — on stdin, one object:
#   { "completedPhases": [ id… ], "phases": [ {id, title, isFinal} … ] }
# Output — one JSON object:
#   { "remaining": [ {id, title, isFinal} … ], "remainingCount": n, "ids": "1, 2.1, 3",
#     "lastIsFinal": true|false }
#
# `ids` is the joined list, so a log line needs no join operator. `lastIsFinal` answers "was the
# Commit & Tag phase in this run" without an index expression.
#
# Exit codes:
#   0 — object printed (remainingCount may be 0)
#   1 — bad arguments, or stdin did not parse

END_PHASE=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --end-phase)
            END_PHASE="${2:?--end-phase requires a value}"
            shift 2
            ;;
        *)
            echo "plan-implement-remaining: unknown argument: $1" >&2
            exit 1
            ;;
    esac
done
command -v yq >/dev/null 2>&1 || {
    echo "plan-implement-remaining: yq is not installed (brew install yq)" >&2
    exit 1
}

payload="$(cat)"
[[ -n "${payload//[[:space:]]/}" ]] || {
    echo "plan-implement-remaining: empty payload on stdin" >&2
    exit 1
}

# "2.12/1" → "1"; "phase-0" → "0"; "2.1" → "2.1".
normalize() {
    local id="${1##*/}"
    printf '%s' "${id#phase-}"
}

# cmp_id a b → 0 when a <= b. Compares dotted ordinals component by component, a missing
# component reading as 0, so 1.2 < 1.10 and 2 > 1.9.
cmp_id_le() {
    local -a left right
    IFS='.' read -r -a left <<<"$1"
    IFS='.' read -r -a right <<<"$2"
    local n=${#left[@]}
    ((${#right[@]} > n)) && n=${#right[@]}
    local i l r
    for ((i = 0; i < n; i++)); do
        l="${left[i]:-0}"
        r="${right[i]:-0}"
        # A non-numeric component compares as 0 rather than aborting the run: an id the agents
        # spelled oddly must not take the whole plan down.
        [[ "$l" =~ ^[0-9]+$ ]] || l=0
        [[ "$r" =~ ^[0-9]+$ ]] || r=0
        ((l < r)) && return 0
        ((l > r)) && return 1
    done
    return 0
}

SEP=$'\x1f'
export SEP

completed=()
while IFS= read -r id; do
    [[ -n "$id" ]] && completed+=("$(normalize "$id")")
done < <(printf '%s' "$payload" | yq -p=json -o=tsv '.completedPhases // [] | .[]' 2>/dev/null || true)

END_NORM=""
[[ -n "$END_PHASE" ]] && END_NORM="$(normalize "$END_PHASE")"

rows=()
last_is_final=false
while IFS="$SEP" read -r id title is_final; do
    [[ -n "$id" ]] || continue
    id="$(normalize "$id")"
    for done_id in ${completed[@]+"${completed[@]}"}; do
        [[ "$done_id" == "$id" ]] && continue 2
    done
    if [[ -n "$END_NORM" ]] && ! cmp_id_le "$id" "$END_NORM"; then
        continue
    fi
    rows+=("$id$SEP$title$SEP$is_final")
    last_is_final="$is_final"
done < <(printf '%s' "$payload" | yq -p=json -o=tsv \
    '.phases // [] | .[] | [.id, (.title // ""), (.isFinal // false)] | join(strenv(SEP))' \
    2>/dev/null || true)

PIR_ROWS="$(printf '%s\n' "${rows[@]+"${rows[@]}"}")" PIR_LAST="$last_is_final" \
    yq -n -o=json \
    '.remaining = (strenv(PIR_ROWS) | split("\n") | map(select(. != "")) | map(
        split(strenv(SEP)) | { "id": .[0], "title": .[1], "isFinal": (.[2] == "true") }))
     | .remainingCount = (.remaining | length)
     | .ids = (.remaining | map(.id) | join(", "))
     | .lastIsFinal = (strenv(PIR_LAST) == "true")'
