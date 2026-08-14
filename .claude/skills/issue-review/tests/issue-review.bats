#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for issue-review/scripts/issue-review.sh
#
# issue-review.sh shows or mutates a single git-bug entry. Argument-validation
# and mutual-exclusion enforcement run before any git-bug call, so those paths
# are hermetic and testable without a live store.

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    SKILL_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    SCRIPT="$SKILL_DIR/scripts/issue-review.sh"
}

# ---------------------------------------------------------------------------
# smoke
# ---------------------------------------------------------------------------

@test "smoke: issue-review --help exits 0" {
    run "$BREW_BASH" "$SCRIPT" --help
    [ "$status" -eq 0 ]
}

# ---------------------------------------------------------------------------
# behavior
# ---------------------------------------------------------------------------

@test "behavior: missing --id exits 1 with error message" {
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -ne 0 ]
    [[ "$output" == *"--id"* ]]
}

@test "behavior: --close combined with --label-add exits 1" {
    run "$BREW_BASH" "$SCRIPT" --id abc123 --close --label-add some-label
    [ "$status" -ne 0 ]
    [[ "$output" == *"mutually exclusive"* ]]
}

@test "behavior: --close combined with --label-rm exits 1" {
    run "$BREW_BASH" "$SCRIPT" --id abc123 --close --label-rm some-label
    [ "$status" -ne 0 ]
    [[ "$output" == *"mutually exclusive"* ]]
}

@test "behavior: --close combined with --comment exits 1" {
    run "$BREW_BASH" "$SCRIPT" --id abc123 --close --comment "some note"
    [ "$status" -ne 0 ]
    [[ "$output" == *"mutually exclusive"* ]]
}

@test "behavior: unknown argument exits 1" {
    run "$BREW_BASH" "$SCRIPT" --id abc123 --unknown-flag
    [ "$status" -ne 0 ]
}
