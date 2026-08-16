#!/usr/bin/env bash
# when: the stop-review-sweep workflow has a gate verdict for one completeness STOP bug and must
#   record it — close the bug with the confirming commit when the gate passed, or label it
#   needs-review with an explanatory comment when it did not.
# usage: stop-review-record.sh --bug <id> --passed true|false [--commit <sha>]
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
# stop-review-record.sh — the write half of the stop-review-sweep workflow (A5).
#
# WHAT IT REPLACES. The workflow used to hand an agent a prose recipe containing the exact
# `source lib/gitbug-store-lock.sh` line, the exact `with_store_lock git bug …` commands, and
# the instruction "wait for each step to succeed before running the next" — with the comment
# "all git-bug mutations run via agent prompts (not inline) so the bespoke JS dialect's
# no-filesystem rule is observed". That reasoning is backwards: a workflow that cannot touch the
# filesystem is a workflow that should be calling a script, not dictating one to a model. The
# store lock in particular is not something to ask an agent to remember — forgetting it
# deadlocks git-bug's bleve index.
#
# It also replaces the workflow's branch. The two arms differed only in which git-bug commands
# to run, which is a function of the verdict, so the verdict is an argument here and the fan-out
# needs no per-item ternary (the emitter refuses one inside a fan-out body, correctly).
#
# Output — one JSON object: { "action": closed|labelled|error, "bugId": …, "detail": … }
#
# Idempotent: closing an already-closed bug and re-adding an existing label are both no-ops in
# git-bug, so a re-run of the sweep is safe.
#
# Exit codes:
#   0 — the object was printed; `action` says what happened, including "error"
#   1 — bad arguments

BUG=""
PASSED=""
COMMIT=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --bug)
            BUG="${2:?--bug requires a value}"
            shift 2
            ;;
        --passed)
            PASSED="${2:?--passed requires a value}"
            shift 2
            ;;
        --commit)
            COMMIT="${2:-}"
            shift 2
            ;;
        *)
            echo "stop-review-record: unknown argument: $1" >&2
            exit 1
            ;;
    esac
done
[[ -n "$BUG" ]] || {
    echo "stop-review-record: --bug is required" >&2
    exit 1
}
case "$PASSED" in
    true | false) ;;
    *)
        echo "stop-review-record: --passed must be true or false" >&2
        exit 1
        ;;
esac

# shellcheck disable=SC1090
source "${HARNESS_LIB_GITBUG_STORE_LOCK:=$(harness exec --path lib/gitbug-store-lock.sh)}"
export HARNESS_LIB_GITBUG_STORE_LOCK

# record_result <action> <detail> — the single output form, so every path prints an object.
record_result() {
    ACTION="$1" DETAIL="$2" BUG_ID="$BUG" \
        yq -n -o=json '.action = strenv(ACTION) | .bugId = strenv(BUG_ID) | .detail = strenv(DETAIL)'
}

if [[ "$PASSED" == "true" ]]; then
    sha="${COMMIT:-(sha not captured)}"
    message="false-positive confirmed; commit at ${sha} — phase-commit-gate.sh exits 0"
    if with_store_lock git bug bug comment add "$BUG" --message "$message" >/dev/null 2>&1 &&
        with_store_lock git bug bug status close "$BUG" >/dev/null 2>&1; then
        record_result closed "commit ${sha}"
    else
        record_result error "could not comment on or close ${BUG}"
    fi
    exit 0
fi

message="stop-review-sweep: phase-commit-gate.sh exits 1 (COMMIT=MISSING) — cannot confirm false-positive; labelled needs-review for manual inspection"
if with_store_lock git bug bug label new "$BUG" needs-review >/dev/null 2>&1 &&
    with_store_lock git bug bug comment add "$BUG" --message "$message" >/dev/null 2>&1; then
    record_result labelled "needs-review label added"
else
    record_result error "could not label or comment on ${BUG}"
fi
