#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# check-gitbug-cs-budget.sh — hold/wait p95 budget pass/fail
# (Plan 2026-08-02-git-bug-cs-performance-analysis-and-store-access-audit, Phase 2).

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    SCRIPTS="$ROOT/.claude/scripts"
    CHECK="$SCRIPTS/check-gitbug-cs-budget.sh"
    HELPER="$(harness exec --path lib/gitbug-store-lock.sh)"
}

@test "check-gitbug-cs-budget.sh has executable header" {
    grep -q '^# when:' "$CHECK"
    grep -q '^# usage:' "$CHECK"
    grep -q '^# approved:' "$CHECK"
}

@test "budget PASS on short hermetic CS JSONL under defaults" {
    LOCK="$(mktemp)"
    TRACE="$(mktemp)"
    # Generate a few sub-ms holds with true under a fixture lock.
    run env GITBUG_STORE_LOCK="$LOCK" GITBUG_CS_TRACE_FILE="$TRACE" "$BREW_BASH" -c '
        source "'"$HELPER"'"
        with_store_lock true
        with_store_lock true
        with_store_lock true
    '
    [ "$status" -eq 0 ]
    [ -s "$TRACE" ]

    run env GITBUG_CS_HOLD_P95_MAX_MS=2000 GITBUG_CS_WAIT_P95_MAX_MS=200 \
        "$BREW_BASH" "$CHECK" --jsonl "$TRACE" --skip-bench
    rm -f "$LOCK" "$TRACE"
    [ "$status" -eq 0 ]
    [[ "$output" == *"PASS"* ]]
}

@test "budget FAIL when hold p95 exceeds ceiling" {
    TRACE="$(mktemp)"
    # Synthetic JSONL with hold_ms well over a tight ceiling.
    cat >"$TRACE" <<'JSONL'
{"ts":"t","wait_ms":1,"hold_ms":5000,"rc":0,"pid":1,"cmd":"x"}
{"ts":"t","wait_ms":1,"hold_ms":5100,"rc":0,"pid":1,"cmd":"x"}
{"ts":"t","wait_ms":1,"hold_ms":5200,"rc":0,"pid":1,"cmd":"x"}
JSONL
    run env GITBUG_CS_HOLD_P95_MAX_MS=100 GITBUG_CS_WAIT_P95_MAX_MS=200 \
        "$BREW_BASH" "$CHECK" --jsonl "$TRACE" --skip-bench
    rm -f "$TRACE"
    [ "$status" -eq 1 ]
    [[ "$output" == *"FAIL hold_ms"* || "$output" == *"FAIL"* ]]
}

@test "budget FAIL when wait p95 exceeds ceiling" {
    TRACE="$(mktemp)"
    cat >"$TRACE" <<'JSONL'
{"ts":"t","wait_ms":900,"hold_ms":1,"rc":0,"pid":1,"cmd":"x"}
{"ts":"t","wait_ms":950,"hold_ms":1,"rc":0,"pid":1,"cmd":"x"}
{"ts":"t","wait_ms":1000,"hold_ms":1,"rc":0,"pid":1,"cmd":"x"}
JSONL
    run env GITBUG_CS_HOLD_P95_MAX_MS=2000 GITBUG_CS_WAIT_P95_MAX_MS=50 \
        "$BREW_BASH" "$CHECK" --jsonl "$TRACE" --skip-bench
    rm -f "$TRACE"
    [ "$status" -eq 1 ]
    [[ "$output" == *"FAIL wait_ms"* || "$output" == *"FAIL"* ]]
}

@test "env override raises ceiling so same JSONL PASSes" {
    TRACE="$(mktemp)"
    cat >"$TRACE" <<'JSONL'
{"ts":"t","wait_ms":900,"hold_ms":1,"rc":0,"pid":1,"cmd":"x"}
{"ts":"t","wait_ms":950,"hold_ms":1,"rc":0,"pid":1,"cmd":"x"}
JSONL
    run env GITBUG_CS_HOLD_P95_MAX_MS=2000 GITBUG_CS_WAIT_P95_MAX_MS=2000 \
        "$BREW_BASH" "$CHECK" --jsonl "$TRACE" --skip-bench
    rm -f "$TRACE"
    [ "$status" -eq 0 ]
    [[ "$output" == *"PASS"* ]]
}

@test "--skip-bench without --jsonl exits 1" {
    run "$BREW_BASH" "$CHECK" --skip-bench
    [ "$status" -eq 1 ]
}
