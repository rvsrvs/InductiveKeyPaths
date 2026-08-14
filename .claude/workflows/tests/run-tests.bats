#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# CLI-contract suite for .claude/workflows/tests/run-tests.sh
# (Plan 2026-08-14-bash-length-backlog-wave-4). Do not invoke the default
# live path — that drives production workflow child suites (meta-suite).
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    TEST_DIR="$(cd "${BATS_TEST_DIRNAME}" && pwd)"
    RUNNER="$TEST_DIR/run-tests.sh"
}

@test "dedicated runner exists next to this suite" {
    [ -f "$RUNNER" ]
}

@test "header documents default usage with no operands" {
    grep -q "Usage: ./run-tests.sh" "$RUNNER"
}

@test "this suite does not invoke the default live runner path" {
    run grep -E '^[[:space:]]*run[[:space:]]+"\$RUNNER"[[:space:]]*$' "$BATS_TEST_FILENAME"
    [ "$status" -ne 0 ]
    run grep -E '^[[:space:]]*run[[:space:]]+"\$BREW_BASH"[[:space:]]+"\$RUNNER"[[:space:]]*$' "$BATS_TEST_FILENAME"
    [ "$status" -ne 0 ]
}

@test "usage documents --dry-run" {
    grep -q -- "--dry-run" "$RUNNER"
}

@test "usage documents --fixture" {
    grep -q -- "--fixture" "$RUNNER"
}

@test "dry-run does not invoke production child suites" {
    run "$BREW_BASH" "$RUNNER" --dry-run
    [ "$status" -eq 0 ]
    [[ "$output" != *"workflow parse gate"* ]]
    [[ "$output" == *"dry-run:"* ]]
}

@test "fixture aims at a bats-owned tree only" {
    fixture="$BATS_TEST_TMPDIR/wf"
    mkdir -p "$fixture"
    run "$BREW_BASH" "$RUNNER" --fixture "$fixture"
    [ "$status" -eq 0 ]
    [[ "$output" == *"fixture"* ]]
    [[ "$output" != *"plan-implement.js STOP-path contracts"* ]]
}
