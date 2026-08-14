#!/usr/bin/env bats
# Judge tests for parse-test-log.sh (Plan 2026-08-13 Phase 5).

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
SCRIPTS_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"
SCRIPT="${SCRIPTS_DIR}/parse-test-log.sh"

setup() { export PROJECT_ROOT="${BATS_TEST_TMPDIR}"; }

@test "parseOldXcodeSummary" {
    [ -f "$SCRIPT" ]
    printf 'Executed 12 tests, with 2 failures (0 unexpected) in 0.4 seconds\n' >"$PROJECT_ROOT/old.log"
    run "$BREW_BASH" "$SCRIPT" "$PROJECT_ROOT/old.log"
    [ "$status" -eq 0 ]
    [[ "$output" == *"TESTS_TOTAL=12"* ]]
    [[ "$output" == *"TESTS_FAILED=2"* ]]
    [[ "$output" == *"FORMAT=old-xcode"* ]]
}

@test "parseNewXcodeCaseLine" {
    [ -f "$SCRIPT" ]
    {
        echo "Test case 'FooTests.testA()' passed on 'My Mac - x86_64'"
        echo "Test case 'FooTests.testB()' failed on 'My Mac - x86_64'"
        echo "Test case 'FooTests.testC()' passed on 'My Mac - x86_64'"
    } >"$PROJECT_ROOT/new.log"
    run "$BREW_BASH" "$SCRIPT" "$PROJECT_ROOT/new.log"
    [ "$status" -eq 0 ]
    [[ "$output" == *"TESTS_TOTAL=3"* ]]
    [[ "$output" == *"TESTS_PASSED=2"* ]]
    [[ "$output" == *"TESTS_FAILED=1"* ]]
    [[ "$output" == *"FORMAT=new-xcode"* ]]
}

@test "parseSwiftTestSummary" {
    [ -f "$SCRIPT" ]
    {
        echo "Test run started."
        echo "✔ InductiveKeyPathTests.testFoo() passed"
        echo "✘ InductiveKeyPathTests.testBar() failed"
        echo "✔ InductiveKeyPathTests.testBaz() passed"
    } >"$PROJECT_ROOT/swift.log"
    run "$BREW_BASH" "$SCRIPT" "$PROJECT_ROOT/swift.log"
    [ "$status" -eq 0 ]
    [[ "$output" == *"TESTS_TOTAL=3"* ]]
    [[ "$output" == *"TESTS_FAILED=1"* ]]
    [[ "$output" == *"FORMAT=swift-test"* ]]
}

@test "parseIgnoresNoise" {
    [ -f "$SCRIPT" ]
    {
        echo "xcpretty ============"
        echo " Compiling Foo.swift"
        echo "Executed 1 test, with 0 failures (0 unexpected) in 0.1 seconds"
    } >"$PROJECT_ROOT/noise.log"
    run "$BREW_BASH" "$SCRIPT" "$PROJECT_ROOT/noise.log"
    [ "$status" -eq 0 ]
    [[ "$output" == *"TESTS_TOTAL=1"* ]]
    [[ "$output" == *"FORMAT=old-xcode"* ]]
}
