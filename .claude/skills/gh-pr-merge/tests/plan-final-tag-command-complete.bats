#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Judge: dedicated suite must parse (bats --count) and mention usage-line flags.
# RED until plan-final-tag.bats is syntactically valid.

bats_require_minimum_version 1.5.0

SUITE="$(cd "$(dirname "$BATS_TEST_FILENAME")" && pwd)/plan-final-tag.bats"

@test "command-complete: dedicated suite parses (bats --count)" {
	run bats --count "$SUITE"
	[ "$status" -eq 0 ]
}

@test "command-complete: dedicated suite mentions --stamp-landed" {
	grep -q -- '--stamp-landed' "$SUITE"
}

@test "command-complete: dedicated suite mentions --title" {
	grep -q -- '--title' "$SUITE"
}

@test "command-complete: dedicated suite mentions --version" {
	grep -q -- '--version' "$SUITE"
}
