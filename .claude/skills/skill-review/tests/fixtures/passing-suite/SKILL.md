---
name: passing-suite
description: This skill should be used when a fixture with a passing test suite is needed to verify that TESTS_PASS=1 is correctly emitted.
---

# Passing Suite

A fixture skill whose `tests/run-tests.sh` runner exists and whose `tests/helper.bats`
always passes. Used to exercise the `TESTS_PASS=1` signal path without causing
recursive test execution.
