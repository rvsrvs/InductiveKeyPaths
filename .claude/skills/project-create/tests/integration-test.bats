#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# CLI-contract suite for project-create/scripts/integration-test.sh
# (Plan 2026-08-14-bash-length-backlog-wave-4). Do not run the live archetype
# matrix as the subject under test.
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    TEST_DIR="$(cd "${BATS_TEST_DIRNAME}" && pwd)"
    RUNNER="$(cd "$TEST_DIR/../scripts" && pwd)/integration-test.sh"
}

@test "dedicated runner exists" {
    [ -f "$RUNNER" ]
}

@test "header documents default all-archetypes usage" {
    grep -q "integration-test.sh" "$RUNNER"
    grep -q "run all archetypes" "$RUNNER"
}

@test "header documents KEEP=1" {
    grep -q "KEEP=1" "$RUNNER"
}

@test "this suite does not invoke the live archetype matrix" {
    run grep -E '^[[:space:]]*run[[:space:]]+"\$BREW_BASH"[[:space:]]+"\$RUNNER"[[:space:]]*$' "$BATS_TEST_FILENAME"
    [ "$status" -ne 0 ]
}

@test "usage documents --dry-run" {
    grep -q -- "--dry-run" "$RUNNER"
}

@test "usage documents --fixture" {
    grep -q -- "--fixture" "$RUNNER"
}

@test "dry-run does not run the live matrix" {
    run "$BREW_BASH" "$RUNNER" --dry-run
    [ "$status" -eq 0 ]
    [[ "$output" == *"dry-run:"* ]]
    [[ "$output" != *"swift build"* ]]
}

@test "fixture aims at a bats-owned tree only" {
    fixture="$BATS_TEST_TMPDIR/itest"
    mkdir -p "$fixture"
    run "$BREW_BASH" "$RUNNER" --fixture "$fixture" --dry-run
    [ "$status" -eq 0 ]
    [[ "$output" == *"$fixture"* ]]
}
