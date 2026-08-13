#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for verify/scripts/get-verify-files.sh
#
# get-verify-files.sh emits a list of files based on the mode selected:
#   --phase PLAN-PHASE : HEAD~1..HEAD diff
#   --branch [BASE_REF]: BASE_REF..HEAD diff
#   (neither)          : staged files (git diff --cached)
#
# All three modes require a git repo context; tests use a minimal fixture repo.

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    SKILL_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    SCRIPT="$SKILL_DIR/scripts/get-verify-files.sh"
    TMP_DIR="$(mktemp -d)"
    git init -q "$TMP_DIR"
    git -C "$TMP_DIR" config user.email "test@test.local"
    git -C "$TMP_DIR" config user.name "Test Suite"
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

@test "smoke: exits 1 with error when no files are staged and no flags given" {
    # Empty repo, nothing staged.
    touch "$TMP_DIR/README.md"
    git -C "$TMP_DIR" add README.md
    git -C "$TMP_DIR" commit -q -m "init"
    # Unstage everything; nothing in the cache.
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"No files to verify"* ]]
}

# ---------------------------------------------------------------------------
# behavior
# ---------------------------------------------------------------------------

@test "behavior: --phase mode prints files changed in HEAD~1..HEAD" {
    # Set up two commits so HEAD~1..HEAD has a known changed file.
    touch "$TMP_DIR/file-a.swift"
    git -C "$TMP_DIR" add file-a.swift
    git -C "$TMP_DIR" commit -q -m "init"
    touch "$TMP_DIR/file-b.swift"
    git -C "$TMP_DIR" add file-b.swift
    git -C "$TMP_DIR" commit -q -m "phase commit"
    run "$BREW_BASH" "$SCRIPT" --phase "2026-08-11-test/1"
    [ "$status" -eq 0 ]
    [[ "$output" == *"file-b.swift"* ]]
}

@test "behavior: --branch mode prints files changed since BASE_REF" {
    # Single commit on main, then add a file.
    touch "$TMP_DIR/base.swift"
    git -C "$TMP_DIR" add base.swift
    git -C "$TMP_DIR" commit -q -m "base"
    BASE_SHA=$(git -C "$TMP_DIR" rev-parse HEAD)
    touch "$TMP_DIR/new.swift"
    git -C "$TMP_DIR" add new.swift
    git -C "$TMP_DIR" commit -q -m "new work"
    run "$BREW_BASH" "$SCRIPT" --branch "$BASE_SHA"
    [ "$status" -eq 0 ]
    [[ "$output" == *"new.swift"* ]]
}

@test "behavior: staged-files mode prints currently staged files" {
    touch "$TMP_DIR/init.swift"
    git -C "$TMP_DIR" add init.swift
    git -C "$TMP_DIR" commit -q -m "init"
    touch "$TMP_DIR/staged.swift"
    git -C "$TMP_DIR" add staged.swift
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"staged.swift"* ]]
}

@test "behavior: unknown argument exits 1" {
    run "$BREW_BASH" "$SCRIPT" --unknown-flag
    [ "$status" -eq 1 ]
    [[ "$output" == *"Unknown argument"* ]]
}

@test "behavior: --phase mode exits non-zero when HEAD~1 does not exist (single commit)" {
    # Only one commit → git diff HEAD~1 HEAD fails (ambiguous revision).
    # The script has set -e so it exits non-zero.
    touch "$TMP_DIR/only.swift"
    git -C "$TMP_DIR" add only.swift
    git -C "$TMP_DIR" commit -q -m "only commit"
    run "$BREW_BASH" "$SCRIPT" --phase "2026-08-11-test/1"
    [ "$status" -ne 0 ]
}
