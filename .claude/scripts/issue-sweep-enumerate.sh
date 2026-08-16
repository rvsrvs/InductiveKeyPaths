#!/usr/bin/env bash
# when: the issue-fix-sweep workflow needs the open kind:bug list sorted P0→P3, or you want
#   that list on the command line — enumerate open bugs, read each one's priority:P* label,
#   optionally keep one tier, sort, and print the set as one JSON object.
# usage: issue-sweep-enumerate.sh [--priority P0|P1|P2|P3]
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
# issue-sweep-enumerate.sh — all of the issue-fix-sweep workflow that was never judgement (A5).
#
# WHAT IT REPLACES. The workflow was one agent handed a shell pipeline as prose — a
# `plan-bug-enumerate.sh | wc -l`, an `awk 'match($3, /priority:(P[0-3])/)'` with a `substr`,
# and a conditional `grep` — followed by a JavaScript `.sort()` over a priority-rank table and
# an arithmetic fallback for `untaggedCount`. A regex, a field split, a sort and a count: four
# of the things Rec H's grammar excludes from a spec and Rec A excludes from an agent, in the
# one workflow that does nothing else. What remains in the spec is a script step and a log line.
#
# `--priority` is case-insensitive here, which is where the old `args.priority.toUpperCase()`
# went: string case folding is parsing, so it belongs on this side of the line.
#
# Output — one JSON object:
#   { "bugs": [ { "id", "priority" } … ], "bugCount": n, "totalOpen": n, "untaggedCount": n }
#
# `bugs` is sorted P0 first. `untaggedCount` counts open bugs carrying no priority:P* label —
# they are skipped, and the sweep says so rather than treating them as P3.
#
# Exit codes:
#   0 — object printed (bugCount may be 0)
#   1 — bad arguments, or the bug store could not be read

PRIORITY=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --priority)
            PRIORITY="${2:?--priority requires a value}"
            shift 2
            ;;
        *)
            echo "issue-sweep-enumerate: unknown argument: $1" >&2
            exit 1
            ;;
    esac
done
PRIORITY="${PRIORITY^^}"
case "$PRIORITY" in
    "" | P0 | P1 | P2 | P3) ;;
    *)
        echo "issue-sweep-enumerate: --priority must be P0, P1, P2 or P3" >&2
        exit 1
        ;;
esac
command -v yq >/dev/null 2>&1 || {
    echo "issue-sweep-enumerate: yq is not installed (brew install yq)" >&2
    exit 1
}

# Columns are id, status, labels, title. The labels column is a comma-joined sorted CSV.
rows=()
total=0
tagged=0
while IFS=$'\t' read -r id _status labels _title; do
    [[ -n "$id" ]] || continue
    total=$((total + 1))
    p=""
    for label in ${labels//,/ }; do
        case "$label" in
            priority:P[0-3])
                p="${label#priority:}"
                break
                ;;
        esac
    done
    [[ -n "$p" ]] || continue
    tagged=$((tagged + 1))
    # The filter narrows what the sweep WORKS ON; it must not change what "untagged" means,
    # so the tally counts the label, not the selection.
    [[ -z "$PRIORITY" || "$p" == "$PRIORITY" ]] || continue
    rows+=("$p"$'\t'"$id")
done < <(harness exec plan-bug-enumerate.sh --kind bug --status open)

# Sorting by the priority column puts P0 first; the id is the tiebreak, so the order is stable
# across runs (which a byte-identical projection downstream depends on).
sorted=()
if ((${#rows[@]} > 0)); then
    while IFS= read -r line; do sorted+=("$line"); done < <(printf '%s\n' "${rows[@]}" | sort)
fi

IS_ROWS="$(printf '%s\n' "${sorted[@]+"${sorted[@]}"}")" IS_TOTAL="$total" IS_TAGGED="$tagged" \
    yq -n -o=json \
    '.bugs = (strenv(IS_ROWS) | split("\n") | map(select(. != "")) | map(
        split("\t") | { "id": .[1], "priority": .[0] }))
     | .bugCount = (.bugs | length)
     | .totalOpen = (strenv(IS_TOTAL) | tonumber)
     | .untaggedCount = ((strenv(IS_TOTAL) | tonumber) - (strenv(IS_TAGGED) | tonumber))'
