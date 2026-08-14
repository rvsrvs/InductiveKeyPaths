#!/usr/bin/env bats
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
bats_require_minimum_version 1.5.0
SUITE="$(cd "$(dirname "$BATS_TEST_FILENAME")" && pwd)/wiki-forest-sync.bats"

@test "command-complete: dedicated suite exists" {
	[[ -f "$SUITE" ]]
}

@test "command-complete: dedicated suite mentions --cache-only" {
	grep -q -- '--cache-only' "$SUITE"
}

@test "command-complete: dedicated suite mentions --stubs-only" {
	grep -q -- '--stubs-only' "$SUITE"
}

@test "command-complete: dedicated suite mentions --owner" {
	grep -q -- '--owner' "$SUITE"
}
