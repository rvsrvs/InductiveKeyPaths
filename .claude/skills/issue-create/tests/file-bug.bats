#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for issue-create/scripts/file-bug.sh
#
# file-bug.sh is the low-level locked git-bug creator. Argument-validation
# rejects missing required flags before touching git-bug, so those paths are
# hermetic and testable without a live store.

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    SKILL_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    SCRIPT="$SKILL_DIR/scripts/file-bug.sh"
}

# ---------------------------------------------------------------------------
# smoke
# ---------------------------------------------------------------------------

@test "smoke: file-bug --help exits 0" {
    run "$BREW_BASH" "$SCRIPT" --help
    [ "$status" -eq 0 ]
}

# ---------------------------------------------------------------------------
# behavior
# ---------------------------------------------------------------------------

@test "behavior: file-bug rejects missing --title" {
    run "$BREW_BASH" "$SCRIPT" --body "Some body text"
    [ "$status" -ne 0 ]
    [[ "$output" == *"title"* ]]
}

@test "behavior: file-bug rejects missing --body" {
    run "$BREW_BASH" "$SCRIPT" --title "A title"
    [ "$status" -ne 0 ]
    [[ "$output" == *"body"* ]]
}

@test "behavior: file-bug rejects unknown argument" {
    run "$BREW_BASH" "$SCRIPT" --unknown-flag value
    [ "$status" -ne 0 ]
}
