#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Judge: basename-matched suite must mention every usage-line flag.

bats_require_minimum_version 1.5.0

SUITE="$(cd "$(dirname "$BATS_TEST_FILENAME")" && pwd)/session-interrupt-audit.bats"

@test "command-complete: dedicated suite mentions --transcript" {
	grep -q -- '--transcript' "$SUITE"
}

@test "command-complete: dedicated suite mentions --most-recent" {
	grep -q -- '--most-recent' "$SUITE"
}

@test "command-complete: dedicated suite mentions --session-id" {
	grep -q -- '--session-id' "$SUITE"
}

@test "command-complete: dedicated suite mentions --threshold-ms" {
	grep -q -- '--threshold-ms' "$SUITE"
}
