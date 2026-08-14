#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for plan-create/scripts/parse-args.sh
#
# parse-args.sh parses a plan title (or legacy Dewey id) and emits KEY=VALUE
# lines: PLAN, PLAN_DIR, FILE, RELEASE, DESCRIPTION.  It delegates slugification
# to parse-plan-id.sh via a relative path from its own script directory, so the
# real shared helper is exercised — no stubs required.  A temporary git repo is
# set up so git rev-parse --show-toplevel succeeds and the same-day-clash
# deduplication loop can probe plans/*.md.

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    SKILL_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    SCRIPT="$SKILL_DIR/scripts/parse-args.sh"
    TMP_DIR="$(mktemp -d)"
    # Minimal git repo so git rev-parse --show-toplevel succeeds.
    git init -q "$TMP_DIR"
    git -C "$TMP_DIR" config user.email "test@test.local"
    git -C "$TMP_DIR" config user.name "Test Suite"
    mkdir -p "$TMP_DIR/plans"
    # Commit so HEAD exists (parse-plan-id.sh needs a valid repo).
    touch "$TMP_DIR/plans/.keep"
    git -C "$TMP_DIR" add .
    git -C "$TMP_DIR" commit -q -m "init"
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

@test "smoke: parse-args exits 0 with a title argument" {
    run "$BREW_BASH" "$SCRIPT" "My Feature"
    [ "$status" -eq 0 ]
}

# ---------------------------------------------------------------------------
# behavior
# ---------------------------------------------------------------------------

@test "behavior: emits PLAN line with today's date prefix for a title" {
    today="$(date -u +%F)"
    run "$BREW_BASH" "$SCRIPT" "Alpha Beta"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q "^PLAN=${today}-"
}

@test "behavior: emits FILE under plans/ directory" {
    run "$BREW_BASH" "$SCRIPT" "Alpha Beta"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^FILE=plans/'
}

@test "behavior: emits RELEASE=patch by default" {
    run "$BREW_BASH" "$SCRIPT" "Some Plan"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^RELEASE=patch$'
}

@test "behavior: emits RELEASE=minor when --release minor is passed" {
    run "$BREW_BASH" "$SCRIPT" "Some Plan" --release minor
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^RELEASE=minor$'
}

@test "behavior: emits RELEASE=major when --release major is passed" {
    run "$BREW_BASH" "$SCRIPT" "Some Plan" --release major
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^RELEASE=major$'
}

@test "behavior: emits DESCRIPTION when a second positional argument is supplied" {
    run "$BREW_BASH" "$SCRIPT" "Some Plan" "A useful description"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^DESCRIPTION=A useful description$'
}

@test "behavior: title is slugified (spaces become hyphens, lowercase)" {
    today="$(date -u +%F)"
    run "$BREW_BASH" "$SCRIPT" "Inductive Key Path"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q "^PLAN=${today}-inductive-key-path$"
}

@test "behavior: Dewey label without --allow-dewey exits 2" {
    run "$BREW_BASH" "$SCRIPT" "3.1"
    [ "$status" -eq 2 ]
    [[ "$output" == *"date-slug"* ]]
}

@test "behavior: Dewey label with --allow-dewey is accepted" {
    run "$BREW_BASH" "$SCRIPT" "3.1" --allow-dewey
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^PLAN=3.1$'
}

@test "behavior: invalid --release value exits 1" {
    run "$BREW_BASH" "$SCRIPT" "Some Plan" --release bad
    [ "$status" -eq 1 ]
}

@test "behavior: no positional arguments exits 1" {
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 1 ]
}
