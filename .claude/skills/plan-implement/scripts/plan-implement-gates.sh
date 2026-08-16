#!/usr/bin/env bash
# when: a plan-implement phase agent has returned and the deterministic completeness gates must
#   run — auto-commit any dirty state, then prove a Phase N commit landed and that every
#   checklist item is marked.
# usage: plan-implement-gates.sh --plan <label> --phase <id> --plan-file <plans/NAME.md>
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
# plan-implement-gates.sh — the three deterministic gates, as one step (A5).
#
# WHAT IT REPLACES, in plan-implement.js: three agents whose prompts were "run the following
# command exactly and report the exit code and raw stdout" and "return passed=true if the script
# exits 0". Three model calls per phase to read `$?` — and the `commitGate?.output ?? 'COMMIT=
# MISSING (gate agent returned no output)'` fallbacks that existed because a model asked for an
# exit status sometimes answers with prose instead.
#
# ORDER MATTERS AND IS THE POINT. Recovery runs FIRST: the phase agent's documented failure mode
# is returning a review-pass result without committing, and the recovery commits that dirty state
# on the phase's behalf so the commit gate sees a commit rather than stopping the whole run. Then
# the commit gate, then the checklist gate — a phase with no commit has nothing to check.
#
# Output — one JSON object:
#   { "passed": true|false, "failedGate": "" | "commit" | "checklist",
#     "recovery": <recovery stdout>, "commitPassed": bool, "commitOutput": …,
#     "checklistPassed": bool, "checklistOutput": …, "output": <the failing gate's output> }
#
# `output` is what a STOP's evidence field wants: the output of whichever gate failed, or the
# commit gate's output when both passed.
#
# Exit codes:
#   0 — object printed (`passed` may be false; a failing gate is data, not a crash)
#   1 — bad arguments

PLAN=""
PHASE=""
PLAN_FILE=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --plan)
            PLAN="${2:?--plan requires a value}"
            shift 2
            ;;
        --phase)
            PHASE="${2:?--phase requires a value}"
            shift 2
            ;;
        --plan-file)
            PLAN_FILE="${2:?--plan-file requires a value}"
            shift 2
            ;;
        *)
            echo "plan-implement-gates: unknown argument: $1" >&2
            exit 1
            ;;
    esac
done
[[ -n "$PLAN" && -n "$PHASE" && -n "$PLAN_FILE" ]] || {
    echo "plan-implement-gates: --plan, --phase and --plan-file are all required" >&2
    exit 1
}
command -v yq >/dev/null 2>&1 || {
    echo "plan-implement-gates: yq is not installed (brew install yq)" >&2
    exit 1
}

recovery="$(harness exec phase-commit-recovery.sh "$PLAN" "$PHASE" 2>&1 || true)"

commit_passed=true
commit_output="$(harness exec phase-commit-gate.sh "$PLAN" "$PHASE" 2>&1)" || commit_passed=false

checklist_passed=true
checklist_output=""
failed_gate=""
if [[ "$commit_passed" == true ]]; then
    checklist_output="$(harness exec phase-checklist-gate.sh "$PLAN_FILE" "$PHASE" 2>&1)" ||
        checklist_passed=false
    [[ "$checklist_passed" == true ]] || failed_gate=checklist
else
    # The checklist gate reads the projected plan file, which a missing commit makes meaningless.
    checklist_passed=false
    checklist_output="(not run — no commit for this phase)"
    failed_gate=commit
fi

passed=true
[[ -z "$failed_gate" ]] || passed=false

output="$commit_output"
[[ "$failed_gate" == checklist ]] && output="$checklist_output"

PIG_RECOVERY="$recovery" PIG_COMMIT_OUT="$commit_output" PIG_CHECK_OUT="$checklist_output" \
    PIG_COMMIT="$commit_passed" PIG_CHECK="$checklist_passed" PIG_PASSED="$passed" \
    PIG_FAILED="$failed_gate" PIG_OUTPUT="$output" \
    yq -n -o=json \
    '.passed = (strenv(PIG_PASSED) == "true")
     | .failedGate = strenv(PIG_FAILED)
     | .recovery = strenv(PIG_RECOVERY)
     | .commitPassed = (strenv(PIG_COMMIT) == "true")
     | .commitOutput = strenv(PIG_COMMIT_OUT)
     | .checklistPassed = (strenv(PIG_CHECK) == "true")
     | .checklistOutput = strenv(PIG_CHECK_OUT)
     | .output = strenv(PIG_OUTPUT)'
