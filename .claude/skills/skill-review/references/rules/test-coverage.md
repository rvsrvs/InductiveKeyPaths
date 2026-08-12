# Test Coverage

| Condition | Severity |
|---|---|
| `scripts/` exists, `tests/` absent | Must fix |
| Any script in `scripts/` has no matching `.bats` | Must fix (named per script) |
| `TESTS_RUNNER_EXISTS=0` but `tests/` exists | Must fix (runner absent) |
| `TESTS_PASS=0` | Must fix |
