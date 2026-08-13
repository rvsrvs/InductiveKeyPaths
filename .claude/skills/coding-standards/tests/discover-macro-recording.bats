#!/usr/bin/env bats
# Judge tests for discover-macro-recording.sh (Plan 2026-08-13 Phase 5).

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
SCRIPT="$(cd "${BATS_TEST_DIRNAME}/../scripts" && pwd)/discover-macro-recording.sh"

setup() { export PROJECT_ROOT="${BATS_TEST_TMPDIR}"; }

@test "discoverPrintsEnvAndTarget" {
    [ -f "$SCRIPT" ]
    run "$BREW_BASH" "$SCRIPT" --suite MacroExpansionTests --test testFoo --target InductiveKeyPathTests
    [ "$status" -eq 0 ]
    [[ "$output" == *"MACRO_TESTING_RECORD="* ]]
    [[ "$output" == *"InductiveKeyPathTests"* ]]
}

@test "discoverDoesNotWriteFiles" {
    [ -f "$SCRIPT" ]
    printf 'let x = 1\n' >"$PROJECT_ROOT/Sample.swift"
    before="$(cksum "$PROJECT_ROOT/Sample.swift")"
    run "$BREW_BASH" "$SCRIPT" --file "$PROJECT_ROOT/Sample.swift" --suite S --test T --target Tgt
    [ "$status" -eq 0 ]
    after="$(cksum "$PROJECT_ROOT/Sample.swift")"
    [ "$before" = "$after" ]
}
