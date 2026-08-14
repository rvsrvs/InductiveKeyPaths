#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Smoke tests for skill-review/scripts/refresh-graph.sh.
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

@test "refresh-graph.sh exists and is executable" {
    SCRIPT_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)/scripts"
    [ -f "$SCRIPT_DIR/refresh-graph.sh" ]
    [ -x "$SCRIPT_DIR/refresh-graph.sh" ]
}

@test "refresh-graph.sh requires an argument" {
    SCRIPT_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)/scripts"
    run "$BREW_BASH" "$SCRIPT_DIR/refresh-graph.sh"
    [ "$status" -ne 0 ]
}
