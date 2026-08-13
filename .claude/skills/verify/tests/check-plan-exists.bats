#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for verify/scripts/check-plan-exists.sh
#
# check-plan-exists.sh resolves a PLAN-PHASE argument to a plan file and prints
# OK or MISSING.  It calls the shared parse-plan-id.sh helper via git rev-parse
# --show-toplevel, so tests use a minimal fixture git repo that contains a
# plans/ directory with a known plan file.

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    SKILL_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    SCRIPT="$SKILL_DIR/scripts/check-plan-exists.sh"
    TMP_DIR="$(mktemp -d)"
    # Minimal git repo with plans/ so parse-plan-id.sh can resolve labels.
    git init -q "$TMP_DIR"
    git -C "$TMP_DIR" config user.email "test@test.local"
    git -C "$TMP_DIR" config user.name "Test Suite"
    mkdir -p "$TMP_DIR/plans"
    touch "$TMP_DIR/plans/.keep"
    git -C "$TMP_DIR" add .
    git -C "$TMP_DIR" commit -q -m "init"
    # Populate .claude/scripts/ with parse-plan-id.sh so the helper resolves.
    REPO="$(git rev-parse --show-toplevel)"
    mkdir -p "$TMP_DIR/.claude/scripts"
    cp "$REPO/.claude/scripts/parse-plan-id.sh" "$TMP_DIR/.claude/scripts/"
    _OLD_PWD="$PWD"
    cd "$TMP_DIR" || return 1
}

teardown() {
    cd "$_OLD_PWD" || return 1
    rm -rf "$TMP_DIR"
}

# ---------------------------------------------------------------------------
# smoke
# ---------------------------------------------------------------------------

@test "smoke: check-plan-exists exits 1 with usage when no argument given" {
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"Usage"* ]]
}

# ---------------------------------------------------------------------------
# behavior
# ---------------------------------------------------------------------------

@test "behavior: prints OK when the plan file exists" {
    # Create a date-slug plan file in the fixture repo.
    touch "$TMP_DIR/plans/2026-08-11-my-feature.md"
    run "$BREW_BASH" "$SCRIPT" "2026-08-11-my-feature/1"
    [ "$status" -eq 0 ]
    [ "$output" = "OK" ]
}

@test "behavior: prints MISSING when no plan file matches" {
    run "$BREW_BASH" "$SCRIPT" "2099-01-01-nonexistent/1"
    [ "$status" -eq 0 ]
    [ "$output" = "MISSING" ]
}

@test "behavior: strips the phase suffix and resolves just the plan id" {
    # The plan part before '/' is the identifier; phase suffix is irrelevant.
    touch "$TMP_DIR/plans/2026-08-11-another-plan.md"
    run "$BREW_BASH" "$SCRIPT" "2026-08-11-another-plan/42"
    [ "$status" -eq 0 ]
    [ "$output" = "OK" ]
}
