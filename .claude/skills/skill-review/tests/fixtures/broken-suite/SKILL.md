---
name: broken-suite
description: This skill should be used when a fixture with a broken test suite is needed to verify that TESTS_PASS=0 is correctly emitted.
---

# Broken Suite

A fixture skill whose `tests/run-tests.sh` runner exists but whose `tests/broken.bats`
always fails. Used to exercise the `TESTS_PASS=0` signal path.
