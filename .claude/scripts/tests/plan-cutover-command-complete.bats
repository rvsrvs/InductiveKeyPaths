#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Judge: dedicated suite must mention every usage-line flag that Phase 0 marked
# as a coverage-hole. RED until plan-cutover.bats covers --status.

bats_require_minimum_version 1.5.0

SUITE="$(cd "$(dirname "$BATS_TEST_FILENAME")" && pwd)/plan-cutover.bats"

@test "command-complete: dedicated suite mentions --status" {
	grep -q -- '--status' "$SUITE"
}
