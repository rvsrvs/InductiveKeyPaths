#!/usr/bin/env bash
# when: the issue-triage workflow has classified bugs and must write each one's priority label
#   and cache entry — one pass over the classified set, individual failures logged and skipped.
# usage: issue-triage-write.sh [--no-cache] < <classified groups as a JSON array>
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
# issue-triage-write.sh — the label writes (A5).
#
# WHAT IT REPLACES, in issue-triage.js: a nested loop that spawned ONE AGENT PER BUG whose entire
# prompt was "run these two shell commands in sequence and report the combined outcome … if both
# exit 0, report 'ok'", followed by `String(result).trim().toLowerCase()` and a
# `startsWith('ok')`. A model was being used as an exit-status reader, once per bug, in both
# modes. It also replaces the `git rev-parse --show-toplevel` agent that existed only to build
# the paths those commands needed — `harness exec` finds them.
#
# Input — on stdin, the classify fan-out's results: a JSON array of `{component, classified}`
# objects (a flat array of `{id, priority}` objects is accepted too).
# Output — one JSON object:
#   { "writeCount": n, "writeErrors": n, "errors": [ {id, step} … ] }
#
# A failure on one bug is recorded and the pass continues, which is what the old JS did and the
# right behaviour: a store hiccup on bug 3 must not cost the other 40 their labels.
#
# Exit codes:
#   0 — object printed (writeErrors may be non-zero)
#   1 — bad arguments, or stdin did not parse

CACHE=true
while [[ $# -gt 0 ]]; do
    case "$1" in
        --no-cache)
            CACHE=false
            shift
            ;;
        *)
            echo "issue-triage-write: unknown argument: $1" >&2
            exit 1
            ;;
    esac
done
command -v yq >/dev/null 2>&1 || {
    echo "issue-triage-write: yq is not installed (brew install yq)" >&2
    exit 1
}

payload="$(cat)"
[[ -n "${payload//[[:space:]]/}" ]] || payload='[]'

# Both shapes flatten to the same list of (id, priority, title) triples: an array of classify
# results, or an already-flat array of classified bugs.
#
# The field separator is US (0x1f), not a tab: tab is an IFS *whitespace* character, so bash
# collapses runs of them and a bug with an empty title would lose a column.
SEP=$'\x1f'
export SEP
rows="$(printf '%s' "$payload" | yq -p=json -o=tsv '
    [.[] | select(. != null) | (.classified // [.]) | .[] | select(. != null)]
    | .[] | [.id, .priority, (.title // "")] | join(strenv(SEP))' 2>/dev/null || true)"

written=0
failed=0
errors=()
while IFS="$SEP" read -r id priority title; do
    [[ -n "$id" && -n "$priority" ]] || continue
    if ! harness exec plan-bug-set-priority.sh "$id" "$priority" >/dev/null 2>&1; then
        failed=$((failed + 1))
        errors+=("$id"$'\t'set-priority)
        continue
    fi
    if [[ "$CACHE" == true ]] && ! harness exec triage-cache-write.sh "$id" "$priority" "$title" >/dev/null 2>&1; then
        # The label is the canonical record and it landed; the cache is an optimisation. Count
        # it as an error so the report is honest, but do not undo the label.
        failed=$((failed + 1))
        errors+=("$id"$'\t'cache-write)
        continue
    fi
    written=$((written + 1))
done <<<"$rows"

ITW_ERRORS="$(printf '%s\n' "${errors[@]+"${errors[@]}"}")" \
ITW_WRITTEN="$written" ITW_FAILED="$failed" \
    yq -n -o=json \
    '.writeCount = (strenv(ITW_WRITTEN) | tonumber)
     | .writeErrors = (strenv(ITW_FAILED) | tonumber)
     | .errors = (strenv(ITW_ERRORS) | split("\n") | map(select(. != "")) | map(
         split("\t") | { "id": .[0], "step": .[1] }))'
