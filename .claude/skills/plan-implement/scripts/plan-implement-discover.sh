#!/usr/bin/env bash
# when: the plan-implement workflow has a plan label (Dewey or date-slug) and needs the plan
#   file it names, as data — the dual-form resolution, once, before anything reads the file.
# usage: plan-implement-discover.sh <plan-label>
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
# plan-implement-discover.sh — the plan label resolved, as data (A5).
#
# WHAT IT REPLACES, in plan-implement.js: an agent told to "run this exactly and report ONLY the
# raw stdout … it prints two lines, PLAN=<id> then PLAN_FILE=<filename>; return the value after
# PLAN_FILE= as planFile (the bare filename, no plans/ prefix)". A model reading two KEY=value
# lines. The resolver is `parse-plan-id.sh` and it has always been deterministic; only the
# reading of it was not.
#
# WHY THE RESOLUTION MATTERS. A Dewey label N resolves to PlanN.md and a date-slug label to
# <slug>.md. Hardcoding a "Plan" prefix — which the workflow must never do — points every ledger
# and plan-file read at a path that does not exist, and a plan whose file cannot be read looks
# like a plan with no completed phases: a silent progress reset on resume.
#
# Output — one JSON object:
#   { "planId": …, "planFile": …, "resolved": true|false }
#
# `resolved` is false, with empty strings, when the resolver rejects the label. That is a fact
# for the workflow to halt on, not a crash: DISCOVER_ERROR is a return value.
#
# Exit codes:
#   0 — object printed (`resolved` may be false)
#   1 — no plan label given

PLAN="${1:-}"
[[ -n "$PLAN" ]] || {
    echo "plan-implement-discover: a plan label is required" >&2
    exit 1
}
[[ $# -eq 1 ]] || {
    echo "plan-implement-discover: takes exactly one argument" >&2
    exit 1
}
command -v yq >/dev/null 2>&1 || {
    echo "plan-implement-discover: yq is not installed (brew install yq)" >&2
    exit 1
}

raw="$(harness exec parse-plan-id.sh "$PLAN" 2>/dev/null || true)"

plan_id=""
plan_file=""
while IFS= read -r line; do
    case "$line" in
        PLAN=*) plan_id="${line#PLAN=}" ;;
        PLAN_FILE=*) plan_file="${line#PLAN_FILE=}" ;;
    esac
done <<<"$raw"

resolved=false
[[ -n "$plan_file" ]] && resolved=true

PID_ID="$plan_id" PID_FILE="$plan_file" PID_RESOLVED="$resolved" \
    yq -n -o=json \
    '.planId = strenv(PID_ID)
     | .planFile = strenv(PID_FILE)
     | .resolved = (strenv(PID_RESOLVED) == "true")'
