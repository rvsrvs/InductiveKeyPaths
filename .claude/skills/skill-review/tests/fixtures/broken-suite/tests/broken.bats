#!/usr/bin/env bats
# Deliberately failing test suite — used to exercise the TESTS_PASS=0 signal path.
# This assertion must never be replaced with a passing test.

@test "broken-suite fixture: always fails (do not fix)" {
    false
}
