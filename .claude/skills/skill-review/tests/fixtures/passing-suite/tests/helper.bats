#!/usr/bin/env bats
# Always-passing test suite — used to exercise the TESTS_PASS=1 signal path
# without triggering recursive test execution.

@test "passing-suite fixture: always passes" {
    true
}
