#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Judge: dedicated suite must mention every usage-line flag that Phase 0 marked
# as a coverage-hole. RED until session-context-growth.bats covers them.

bats_require_minimum_version 1.5.0

SUITE="$(cd "$(dirname "$BATS_TEST_FILENAME")" && pwd)/session-context-growth.bats"

@test "command-complete: dedicated suite mentions --threshold" {
	grep -q -- '--threshold' "$SUITE"
}

@test "command-complete: dedicated suite mentions --project" {
	grep -q -- '--project' "$SUITE"
}

@test "command-complete: dedicated suite mentions --session-id" {
	grep -q -- '--session-id' "$SUITE"
}

@test "command-complete: dedicated suite mentions --most-recent" {
	grep -q -- '--most-recent' "$SUITE"
}

@test "command-complete: dedicated suite mentions --since-minutes" {
	grep -q -- '--since-minutes' "$SUITE"
}
