#!/usr/bin/env bats
# Tests for .claude/scripts/lib/wiki-root.sh — shared WIKI_ROOT path-resolution helper.
#
# wiki-root.sh is a sourceable library that locates the wt/wiki worktree from any
# session context. The D2 pattern uses `git rev-parse --git-common-dir`:
#   - Main repo root → returns ".git" (relative) → use --show-toplevel
#   - Slot worktree  → returns absolute path to main .git → dirname gives main root
#
# Tests cover:
#   1. Source from the main repo root → WIKI_ROOT resolves correctly
#   2. Source from a slot worktree   → same WIKI_ROOT (and same MAIN_ROOT)
#   3. Error message when the wiki worktree does not exist
#   4. Error message when not inside a git repository

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
WIKI_ROOT_LIB="${BATS_TEST_DIRNAME}/../lib/wiki-root.sh"

# ---------------------------------------------------------------------------
# Fixture helpers
# ---------------------------------------------------------------------------

setup() {
    # Build a minimal fixture: a main bare repo, a work clone with a
    # .worktrees/wiki worktree on an orphan branch, and a slot worktree.
    FIXTURE_DIR="$(mktemp -d)"
    OLD_PWD="$PWD"

    local remote="$FIXTURE_DIR/remote.git"
    MAIN_CLONE="$FIXTURE_DIR/main"

    # Resolve through symlinks so macOS /var → /private/var doesn't bite us
    FIXTURE_DIR="$(cd "$FIXTURE_DIR" && pwd -P)"
    remote="$FIXTURE_DIR/remote.git"
    MAIN_CLONE="$FIXTURE_DIR/main"

    # Bare remote
    git init -q --bare "$remote"

    # Work clone
    git init -q "$MAIN_CLONE"
    git -C "$MAIN_CLONE" config user.email "test@test.local"
    git -C "$MAIN_CLONE" config user.name "Test Suite"
    git -C "$MAIN_CLONE" config commit.gpgsign false
    git -C "$MAIN_CLONE" remote add origin "$remote"

    # Seed master with one commit so branches have a base
    printf 'seed\n' >"$MAIN_CLONE/seed.txt"
    git -C "$MAIN_CLONE" add seed.txt
    git -C "$MAIN_CLONE" commit -q -m "seed"
    git -C "$MAIN_CLONE" branch -M master
    git -C "$MAIN_CLONE" push -q -u origin master

    # Create the wt/wiki orphan branch on the remote so the worktree add works
    git -C "$MAIN_CLONE" switch -q --orphan wt/wiki
    printf 'wiki home\n' >"$MAIN_CLONE/Home.md"
    git -C "$MAIN_CLONE" add Home.md
    git -C "$MAIN_CLONE" commit -q -m "init wiki"
    git -C "$MAIN_CLONE" push -q -u origin wt/wiki
    git -C "$MAIN_CLONE" checkout -q master

    # Add .worktrees/wiki worktree
    mkdir -p "$MAIN_CLONE/.worktrees"
    git -C "$MAIN_CLONE" worktree add -q "$MAIN_CLONE/.worktrees/wiki" wt/wiki

    # Add a slot worktree (simulates a slot[1-4] context)
    git -C "$MAIN_CLONE" branch wt/slot99
    SLOT_WT="$MAIN_CLONE/.worktrees/slot99"
    git -C "$MAIN_CLONE" worktree add -q "$SLOT_WT" wt/slot99
    export PROJECT_ROOT="$MAIN_CLONE"
}

teardown() {
    cd "$OLD_PWD" || return 1
    rm -rf "$FIXTURE_DIR"
    unset FIXTURE_DIR OLD_PWD MAIN_CLONE SLOT_WT PROJECT_ROOT
}

# ---------------------------------------------------------------------------
# 1. Source from the main repo root
# ---------------------------------------------------------------------------

@test "main repo root: WIKI_ROOT resolves to .worktrees/wiki" {
    run "$BREW_BASH" -c "
        cd '$MAIN_CLONE' || exit 1
        source '$WIKI_ROOT_LIB' || exit 1
        printf '%s\n' \"\$WIKI_ROOT\"
    "
    [ "$status" -eq 0 ]
    [ "$output" = "$MAIN_CLONE/.worktrees/wiki" ]
}

@test "main repo root: MAIN_ROOT equals the main clone path" {
    run "$BREW_BASH" -c "
        cd '$MAIN_CLONE' || exit 1
        source '$WIKI_ROOT_LIB' || exit 1
        printf '%s\n' \"\$MAIN_ROOT\"
    "
    [ "$status" -eq 0 ]
    [ "$output" = "$MAIN_CLONE" ]
}

# ---------------------------------------------------------------------------
# 2. Source from a slot worktree
# ---------------------------------------------------------------------------

@test "slot worktree: WIKI_ROOT resolves to the same .worktrees/wiki" {
    run "$BREW_BASH" -c "
        cd '$SLOT_WT' || exit 1
        source '$WIKI_ROOT_LIB' || exit 1
        printf '%s\n' \"\$WIKI_ROOT\"
    "
    [ "$status" -eq 0 ]
    [ "$output" = "$MAIN_CLONE/.worktrees/wiki" ]
}

@test "slot worktree: MAIN_ROOT equals main repo root (not slot path)" {
    run "$BREW_BASH" -c "
        cd '$SLOT_WT' || exit 1
        source '$WIKI_ROOT_LIB' || exit 1
        printf '%s\n' \"\$MAIN_ROOT\"
    "
    [ "$status" -eq 0 ]
    [ "$output" = "$MAIN_CLONE" ]
}

@test "main root and slot worktree: both MAIN_ROOT values are equal" {
    local main_root slot_root

    main_root="$("$BREW_BASH" -c "
        cd '$MAIN_CLONE' || exit 1
        source '$WIKI_ROOT_LIB' || exit 1
        printf '%s\n' \"\$MAIN_ROOT\"
    ")"
    slot_root="$("$BREW_BASH" -c "
        cd '$SLOT_WT' || exit 1
        source '$WIKI_ROOT_LIB' || exit 1
        printf '%s\n' \"\$MAIN_ROOT\"
    ")"

    [ "$main_root" = "$slot_root" ]
}

# ---------------------------------------------------------------------------
# 3. Missing wiki worktree → clear error message + non-zero exit
# ---------------------------------------------------------------------------

@test "missing wiki worktree: prints error and exits non-zero" {
    # Point wiki-root at a temp git repo that has no .worktrees/wiki
    local tmp_repo
    tmp_repo="$(mktemp -d)"
    git init -q "$tmp_repo"
    git -C "$tmp_repo" config user.email "test@test.local"
    git -C "$tmp_repo" config user.name "Test Suite"
    git -C "$tmp_repo" config commit.gpgsign false
    printf 'x\n' >"$tmp_repo/x.txt"
    git -C "$tmp_repo" add x.txt
    git -C "$tmp_repo" commit -q -m "init"

    run "$BREW_BASH" -c "
        cd '$tmp_repo' || exit 1
        export PROJECT_ROOT='$tmp_repo'
        source '$WIKI_ROOT_LIB'
    "
    rm -rf "$tmp_repo"

    [ "$status" -ne 0 ]
    [[ "$output" == *"wiki worktree not found"* ]]
    [[ "$output" == *"git worktree add"* ]]
}

# ---------------------------------------------------------------------------
# 4. Not inside a git repository → clear error message + non-zero exit
# ---------------------------------------------------------------------------

@test "not in a git repo: prints error and exits non-zero" {
    local tmp_dir
    tmp_dir="$(mktemp -d)"

    run "$BREW_BASH" -c "
        cd '$tmp_dir' || exit 1
        source '$WIKI_ROOT_LIB'
    "
    rm -rf "$tmp_dir"

    [ "$status" -ne 0 ]
    [[ "$output" == *"not inside a git repository"* ]]
}
