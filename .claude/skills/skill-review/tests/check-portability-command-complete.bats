#!/usr/bin/env bats
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
bats_require_minimum_version 1.5.0
SUITE="$(cd "$(dirname "$BATS_TEST_FILENAME")" && pwd)/check-portability.bats"

@test "command-complete: dedicated suite mentions --list-portable" {
	grep -q -- '--list-portable' "$SUITE"
}
