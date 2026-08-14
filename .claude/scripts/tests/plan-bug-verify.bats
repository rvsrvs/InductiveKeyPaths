#!/usr/bin/env bats
# Judge tests for plan-bug-verify.sh store-health subcommands (Plan 2026-08-13 Phase 6).

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
SCRIPTS_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"
SCRIPT="${SCRIPTS_DIR}/plan-bug-verify.sh"

setup() { export PROJECT_ROOT="${BATS_TEST_TMPDIR}"; }

@test "verifyToolPresent" {
    [ -f "$SCRIPT" ]
    run "$BREW_BASH" "$SCRIPT" tool
    [ "$status" -eq 0 ]
    [[ "$output" == *"git-bug"* ]] || [[ "$output" == *"version"* ]]
}

@test "verifyLeftoverOpenAfterMerge" {
    [ -f "$SCRIPT" ]
    printf '%s\n' '[{"id":"deadbeef","status":"open","labels":["kind:plan","merged"]}]' >"$PROJECT_ROOT/snap.json"
    run env GITBUG_SNAPSHOT_FILE="$PROJECT_ROOT/snap.json" PROJECT_ROOT="$PROJECT_ROOT" \
        "$BREW_BASH" "$SCRIPT" leftover-open
    [ "$status" -eq 1 ]
}

@test "verifyLandedImpliesClosedStillDefault" {
    [ -f "$SCRIPT" ]
    printf '%s\n' '[{"id":"cafebabe","status":"closed","labels":["kind:plan","landed:0.0.0"]}]' >"$PROJECT_ROOT/snap.json"
    run env GITBUG_SNAPSHOT_FILE="$PROJECT_ROOT/snap.json" PROJECT_ROOT="$PROJECT_ROOT" \
        "$BREW_BASH" "$SCRIPT" landed-implies-closed
    [ "$status" -eq 0 ]
}
