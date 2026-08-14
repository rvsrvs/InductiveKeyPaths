#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/phase-commit-gate.sh
#
# Three principal cases:
#   1. A commit whose subject matches "Plan <label> · Phase <id>" exists on HEAD → exit 0, COMMIT=<sha>
#   2. No matching commit exists on HEAD → exit 1, COMMIT=MISSING
#   3. Missing args → exit 1, usage message on stderr

SCRIPT="$(git rev-parse --show-toplevel)/.claude/scripts/phase-commit-gate.sh"

# ---------------------------------------------------------------------------
# Fixture helpers: isolated git repos with hermetic commits.
# Each test that needs a real git history builds its own temp repo.
# ---------------------------------------------------------------------------

# make_git_repo <dir>
#   Initialises a bare-minimum git repo in <dir> (config + initial commit).
make_git_repo() {
    local dir="$1"
    git init -q "$dir"
    git -C "$dir" config user.email "test@test.local"
    git -C "$dir" config user.name "Test Suite"
    git -C "$dir" config commit.gpgsign false
    # Initial commit — needed so HEAD resolves.
    echo "init" >"$dir/init.txt"
    git -C "$dir" add init.txt
    git -C "$dir" commit -q -m "initial commit"
}

# ---------------------------------------------------------------------------
# Case 1: matching commit exists → exit 0, COMMIT=<sha>, CLEAN=yes
# ---------------------------------------------------------------------------

@test "matching commit on HEAD → exit 0, COMMIT=<sha>, CLEAN=yes" {
    TMPDIR="$(mktemp -d)"
    make_git_repo "$TMPDIR"

    # The script now resolves WORKTREE from $0 (not cwd), so install a copy at
    # the expected depth inside the fixture repo: <repo>/.claude/scripts/<name>.sh
    # Commit it first so it doesn't show as untracked when CLEAN=yes is checked.
    mkdir -p "$TMPDIR/.claude/scripts"
    cp "$SCRIPT" "$TMPDIR/.claude/scripts/phase-commit-gate.sh"
    git -C "$TMPDIR" add .claude
    git -C "$TMPDIR" commit -q -m "chore: install gate script"

    # Add a commit whose subject matches the expected pattern.
    echo "phase1" >"$TMPDIR/phase1.txt"
    git -C "$TMPDIR" add phase1.txt
    git -C "$TMPDIR" commit -q -m "Plan 2026-08-09-example · Phase 1 — Implement Gate"

    # Capture the short SHA git log --oneline would show.
    EXPECTED_SHA="$(git -C "$TMPDIR" log --oneline | head -1 | awk '{print $1}')"

    run "$BREW_BASH" "$TMPDIR/.claude/scripts/phase-commit-gate.sh" \
        "2026-08-09-example" "1"

    rm -rf "$TMPDIR"

    [ "$status" -eq 0 ]
    [[ "$output" == *"COMMIT=${EXPECTED_SHA}"* ]]
    [[ "$output" == *"CLEAN=yes"* ]]
}

# ---------------------------------------------------------------------------
# Case 2: no matching commit → exit 1, COMMIT=MISSING
# ---------------------------------------------------------------------------

@test "no matching commit → exit 1, COMMIT=MISSING" {
    TMPDIR="$(mktemp -d)"
    make_git_repo "$TMPDIR"

    # Add an unrelated commit (subject does NOT match).
    echo "other" >"$TMPDIR/other.txt"
    git -C "$TMPDIR" add other.txt
    git -C "$TMPDIR" commit -q -m "chore: unrelated commit"

    # Install a copy at the expected depth so $0-derived WORKTREE resolves to the fixture.
    mkdir -p "$TMPDIR/.claude/scripts"
    cp "$SCRIPT" "$TMPDIR/.claude/scripts/phase-commit-gate.sh"

    run "$BREW_BASH" "$TMPDIR/.claude/scripts/phase-commit-gate.sh" \
        "2026-08-09-example" "1"

    rm -rf "$TMPDIR"

    [ "$status" -eq 1 ]
    [[ "$output" == *"COMMIT=MISSING"* ]]
}

# ---------------------------------------------------------------------------
# Case 3: missing args → exit 1, usage on stderr
# ---------------------------------------------------------------------------

@test "missing args → exit 1, usage message" {
    # No git repo context needed — the arg check fires before any git call.
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"usage:"* ]] || [[ "$stderr" == *"usage:"* ]]
}

@test "only one arg → exit 1, usage message" {
    run "$BREW_BASH" "$SCRIPT" "2026-08-09-example"
    [ "$status" -eq 1 ]
    [[ "$output" == *"usage:"* ]] || [[ "$stderr" == *"usage:"* ]]
}
