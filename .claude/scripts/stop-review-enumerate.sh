#!/usr/bin/env bash
# when: the stop-review-sweep workflow needs the completeness-class STOP bugs to sweep, or you
#   want that list on the command line — resolve either an explicit bug-id list or every open
#   kind:bug whose title carries both "STOP" and "(completeness)", read each body's stop-cause
#   line, and print the set as one JSON object.
# usage: stop-review-enumerate.sh [<bug-id> …]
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
# stop-review-enumerate.sh — the deterministic half of the stop-review-sweep workflow (A5).
#
# WHAT IT REPLACES. The workflow's Enumerate phase was an agent handed one of two prose recipes:
# "run plan-bug-enumerate.sh, split the TSV, keep rows whose title contains STOP and
# (completeness), then read each body and parse `stop-cause: plan=… phase=… class=…`". Every
# clause of that is a filter and a field split — the two things Rec H's grammar excludes from a
# spec and Rec A excludes from an agent. None of it is a judgement, so none of it belongs to a
# model.
#
# With no arguments it sweeps; with bug ids it resolves exactly those, which is the same
# `args.bugIds ? … : …` choice the workflow used to make in JavaScript.
#
# Output — one JSON object:
#   { "bugs": [ { "id", "title", "planLabel", "phaseId" } … ], "bugCount": n, "skipped": [ id … ] }
#
# A bug whose body carries no completeness stop-cause line is reported in `skipped` rather than
# guessed at: without plan+phase there is nothing to gate, and inventing them would close a bug
# on evidence that was never read.
#
# Exit codes:
#   0 — object printed (bugCount may be 0)
#   1 — the bug store could not be read

command -v yq >/dev/null 2>&1 || {
    echo "stop-review-enumerate: yq is not installed (brew install yq)" >&2
    exit 1
}
REPO="$(git rev-parse --show-toplevel)" || exit 1
readonly REPO

# stop_review_body <id> — the bug's rendered body, or empty when it cannot be read.
stop_review_body() {
    git -C "$REPO" bug bug show "$1" 2>/dev/null || true
}

# stop_review_cause <body> — "plan<TAB>phase" from the completeness stop-cause line, or empty.
# The line's shape is fixed by plan-stop-triage.sh:
#   stop-cause: plan=<label> phase=<id> class=completeness [code=<n>]
stop_review_cause() {
    local line plan phase
    line="$(printf '%s\n' "$1" | grep -m1 -E '^[[:space:]]*stop-cause: plan=.* class=completeness' || true)"
    [[ -n "$line" ]] || return 0
    plan="${line#*plan=}"
    plan="${plan%% *}"
    phase="${line#*phase=}"
    phase="${phase%% *}"
    [[ -n "$plan" && -n "$phase" ]] || return 0
    printf '%s\t%s\n' "$plan" "$phase"
}

# stop_review_candidates [<id>…] — one "id<TAB>title" line per bug to consider.
stop_review_candidates() {
    local id
    if [[ $# -gt 0 ]]; then
        for id in "$@"; do
            printf '%s\t%s\n' "$id" "$(stop_review_body "$id" | head -1)"
        done
        return 0
    fi
    # Columns are id, status, labels, title.
    harness exec plan-bug-enumerate.sh --kind bug --status open |
        awk -F'\t' '$4 ~ /STOP/ && $4 ~ /\(completeness\)/ { print $1 "\t" $4 }'
}

rows=()
skipped=()
while IFS=$'\t' read -r id title; do
    [[ -n "$id" ]] || continue
    cause="$(stop_review_cause "$(stop_review_body "$id")")"
    if [[ -z "$cause" ]]; then
        skipped+=("$id")
        continue
    fi
    IFS=$'\t' read -r plan phase <<<"$cause"
    rows+=("$id"$'\t'"$title"$'\t'"$plan"$'\t'"$phase")
done < <(stop_review_candidates "$@")

SR_ROWS="$(printf '%s\n' "${rows[@]+"${rows[@]}"}")" \
    SR_SKIPPED="$(printf '%s\n' "${skipped[@]+"${skipped[@]}"}")" \
    yq -n -o=json \
    '.bugs = (strenv(SR_ROWS) | split("\n") | map(select(. != "")) | map(
        split("\t") | { "id": .[0], "title": .[1], "planLabel": .[2], "phaseId": .[3] }))
     | .bugCount = (.bugs | length)
     | .skipped = (strenv(SR_SKIPPED) | split("\n") | map(select(. != "")))'
