#!/usr/bin/env bash
# when: the stop-review-sweep workflow must gate one completeness STOP bug — run
#   phase-commit-gate.sh for that bug's plan label and phase id and report the verdict, the
#   confirming commit and the raw gate output as one JSON object keyed by the bug id.
# usage: stop-review-gate.sh --bug <id> --plan <plan-label> --phase <phase-id>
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
# stop-review-gate.sh — the read half of the stop-review-sweep workflow (A5).
#
# WHY A WRAPPER RATHER THAN A CHANGE TO phase-commit-gate.sh. That script's contract is its
# `COMMIT=<sha>` / `CLEAN=yes|no` key-value output, and phase-implement and phase-review both
# read it; turning it into a JSON emitter would be a breaking change to three callers to suit
# one. So this file adapts, and the adaptation is the eviction: the old workflow asked an agent
# to "return passed=true if the script exits 0" and to pick the SHA out of the stdout, which is
# an exit-code test and a field split with a model in the middle of them.
#
# It also carries the bug id through, so the recorder step downstream can address its subject
# without the workflow having to zip two lists together — something Rec H's grammar has no way
# of expressing, and rightly.
#
# Output — one JSON object: { "bugId", "passed", "commit", "output" }
#
# Exit codes:
#   0 — the object was printed; `passed` carries the gate's verdict
#   1 — bad arguments

BUG=""
PLAN=""
PHASE=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --bug)
            BUG="${2:?--bug requires a value}"
            shift 2
            ;;
        --plan)
            PLAN="${2:?--plan requires a value}"
            shift 2
            ;;
        --phase)
            PHASE="${2:?--phase requires a value}"
            shift 2
            ;;
        *)
            echo "stop-review-gate: unknown argument: $1" >&2
            exit 1
            ;;
    esac
done
[[ -n "$BUG" && -n "$PLAN" && -n "$PHASE" ]] || {
    echo "stop-review-gate: --bug, --plan and --phase are all required" >&2
    exit 1
}
command -v yq >/dev/null 2>&1 || {
    echo "stop-review-gate: yq is not installed (brew install yq)" >&2
    exit 1
}

out=""
passed=false
if out="$(harness exec phase-commit-gate.sh "$PLAN" "$PHASE" 2>&1)"; then
    passed=true
fi

# COMMIT=MISSING is the gate's way of saying "no confirming commit", so it is not a sha.
commit="$(printf '%s\n' "$out" | grep -m1 -E '^COMMIT=' || true)"
commit="${commit#COMMIT=}"
[[ "$commit" == "MISSING" ]] && commit=""

SR_BUG="$BUG" SR_PASSED="$passed" SR_COMMIT="$commit" SR_OUTPUT="$out" \
    yq -n -o=json \
    '.bugId = strenv(SR_BUG)
     | .passed = (strenv(SR_PASSED) == "true")
     | .commit = strenv(SR_COMMIT)
     | .output = strenv(SR_OUTPUT)'
