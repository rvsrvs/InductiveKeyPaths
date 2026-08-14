#!/usr/bin/env bats
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
bats_require_minimum_version 1.5.0
SUITE="$(cd "$(dirname "$BATS_TEST_FILENAME")" && pwd)/session-subagent-audit.bats"

@test "command-complete: dedicated suite mentions --sidechains" {
	grep -q -- '--sidechains' "$SUITE"
}

@test "command-complete: dedicated suite mentions --top" {
	grep -q -- '--top' "$SUITE"
}

@test "command-complete: dedicated suite mentions --transcript" {
	grep -q -- '--transcript' "$SUITE"
}

@test "command-complete: dedicated suite mentions --verbose" {
	grep -q -- '--verbose' "$SUITE"
}
