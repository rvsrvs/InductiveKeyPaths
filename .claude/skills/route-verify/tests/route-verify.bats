#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for the route-contract harness in route-verify/scripts/assert-route.sh.
#
# The harness verifies route/state-transition contracts (D4): given a state, a
# small pure route function emits the expected label. These tests prove the
# harness itself works on a checked-in sample route function
# (tests/fixtures/sample-route.sh), in both directions:
#   - true-positive: a correct contract passes;
#   - mismatch-detected: a wrong expected label fails (fail-closed, §17.3).

setup() {
    SKILL_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"
    HARNESS="$SKILL_DIR/scripts/assert-route.sh"
    SAMPLE="$SKILL_DIR/tests/fixtures/sample-route.sh"
    CONTRACT="$SKILL_DIR/tests/fixtures/sample-route.contract"
    # shellcheck disable=SC1090  # harness path is a runtime value
    source "$HARNESS"
}

# ---------------------------------------------------------------------------
# assert_route — single-contract API (used by callers embedding the harness).
# ---------------------------------------------------------------------------

@test "match: no error routes to execute" {
    run assert_route "$SAMPLE" "route_after_validation" "" "execute"
    [ "$status" -eq 0 ]
}

@test "match: error with budget remaining routes to retry" {
    run assert_route "$SAMPLE" "route_after_validation" "E 1" "retry"
    [ "$status" -eq 0 ]
}

@test "match: error with budget exhausted routes to fail" {
    run assert_route "$SAMPLE" "route_after_validation" "E 3" "fail"
    [ "$status" -eq 0 ]
}

# ---------------------------------------------------------------------------
# Mismatch detection — a wrong expected label must fail, not silently pass.
# ---------------------------------------------------------------------------

@test "mismatch: wrong label is detected (non-zero exit)" {
    run assert_route "$SAMPLE" "route_after_validation" "E 1" "execute"
    [ "$status" -ne 0 ]
}

@test "mismatch: reports Expected-vs-Actual on stderr" {
    run assert_route "$SAMPLE" "route_after_validation" "E 99" "retry"
    [ "$status" -ne 0 ]
    [[ "$output" == *"expected='retry'"* ]]
    [[ "$output" == *"actual='fail'"* ]]
}

# ---------------------------------------------------------------------------
# run_fixture_file — CLI driver over a whole contract file.
# ---------------------------------------------------------------------------

@test "fixture file: all sample contracts pass" {
    run run_fixture_file "$SAMPLE" "$CONTRACT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"5/5 passed"* ]]
}

@test "fixture file: a broken contract fails closed" {
    broken="$(mktemp)"
    printf 'route_after_validation | E 1 | execute\n' >"$broken"
    run run_fixture_file "$SAMPLE" "$broken"
    rm -f "$broken"
    [ "$status" -ne 0 ]
}

@test "fixture file: an empty fixture fails closed" {
    empty="$(mktemp)"
    printf '# only a comment\n\n' >"$empty"
    run run_fixture_file "$SAMPLE" "$empty"
    rm -f "$empty"
    [ "$status" -ne 0 ]
}

# ---------------------------------------------------------------------------
# CLI entry point — direct invocation drives the fixture file.
# ---------------------------------------------------------------------------

@test "CLI: assert-route.sh runs the sample contract file and passes" {
    run "$BREW_BASH" "$HARNESS" "$SAMPLE" "$CONTRACT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"5/5 passed"* ]]
}

@test "CLI: missing target script fails closed" {
    run "$BREW_BASH" "$HARNESS" "/no/such/script.sh" "$CONTRACT"
    [ "$status" -ne 0 ]
}
