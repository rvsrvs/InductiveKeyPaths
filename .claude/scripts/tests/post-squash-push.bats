#!/usr/bin/env bats
# Tests for .claude/scripts/post-squash-push.sh — detects post-land-prep squash state
# (wt/* branch behind its remote tracking ref with a land-prep squash commit subject)
# and pushes --force-with-lease instead of attempting a conflicting rebase.
load 'lib/test-utils.bash'

POST_SQUASH_SCRIPT="${_SCRIPTS_DIR}/post-squash-push.sh"

# ---------------------------------------------------------------------------
# Fixture helpers
# ---------------------------------------------------------------------------
setup() {
    FIXTURE_ROOT="$(mktemp -d)"
    _OLD_PWD="$PWD"

    # bare remote
    git init -q --bare "$FIXTURE_ROOT/remote.git"

    # working clone
    git clone -q "$FIXTURE_ROOT/remote.git" "$FIXTURE_ROOT/repo"
    git -C "$FIXTURE_ROOT/repo" config user.email "test@test.local"
    git -C "$FIXTURE_ROOT/repo" config user.name "Test"

    cd "$FIXTURE_ROOT/repo" || return 1

    # initial commit on master so the remote has a HEAD
    echo "root" > README.md
    git add README.md
    git commit -q -m "root"
    git push -q origin HEAD:master
}

teardown() {
    cd "$_OLD_PWD" || return 1
    rm -rf "$FIXTURE_ROOT"
    unset FIXTURE_ROOT _OLD_PWD
}

# push N commits to origin/BRANCH then create a local squash commit on top of master
_setup_squash_divergence() {
    local branch="$1" phase_count="${2:-2}" version="${3:-0.3.46}"
    local master_ref
    master_ref=$(git rev-parse origin/master)

    # push pre-squash phase commits to origin/BRANCH
    git checkout -q -b "$branch" master
    local i
    for i in $(seq 1 "$phase_count"); do
        echo "phase $i" >> changes.md
        git add changes.md
        git commit -q -m "Phase $i work"
    done
    git push -q origin "$branch"

    # reset local to master, then create one land-prep squash commit
    git checkout -q master
    git checkout -q -b "${branch}-local" master
    git checkout -q -B "$branch" master

    echo "phase 1" >> changes.md
    echo "phase 2" >> changes.md
    git add changes.md
    git commit -q -m "Plan 2026-08-06-session-refine-skill · Phase 4 — land ${version}"
}

# ---------------------------------------------------------------------------
# 1. Not a wt/* branch → SQUASH_PUSH=false (branch check short-circuits)
# ---------------------------------------------------------------------------
@test "non-wt branch: SQUASH_PUSH=false" {
    # stay on master (or whatever the default is)
    run "$BREW_BASH" "$POST_SQUASH_SCRIPT" --detect-only
    [ "$status" -eq 0 ]
    [[ "$output" == *"SQUASH_PUSH=false"* ]]
    [[ "$output" == *"not a wt/* branch"* ]]
}

# ---------------------------------------------------------------------------
# 2. wt/* branch, no remote tracking ref → SQUASH_PUSH=false
# ---------------------------------------------------------------------------
@test "wt/* branch with no remote ref: SQUASH_PUSH=false" {
    git checkout -q -b wt/slot4 master
    run "$BREW_BASH" "$POST_SQUASH_SCRIPT" --detect-only
    [ "$status" -eq 0 ]
    [[ "$output" == *"SQUASH_PUSH=false"* ]]
    [[ "$output" == *"no remote tracking ref"* ]]
}

# ---------------------------------------------------------------------------
# 3. wt/* branch, in sync with remote → SQUASH_PUSH=false
# ---------------------------------------------------------------------------
@test "wt/* branch in sync with remote: SQUASH_PUSH=false" {
    git checkout -q -b wt/slot4 master
    git push -q origin wt/slot4
    run "$BREW_BASH" "$POST_SQUASH_SCRIPT" --detect-only
    [ "$status" -eq 0 ]
    [[ "$output" == *"SQUASH_PUSH=false"* ]]
    [[ "$output" == *"no squash divergence"* ]]
}

# ---------------------------------------------------------------------------
# 4. wt/* branch behind remote, but HEAD subject is NOT a land-prep commit
# ---------------------------------------------------------------------------
@test "wt/* branch behind remote, non-squash subject: SQUASH_PUSH=false" {
    git checkout -q -b wt/slot4 master
    # push two commits to origin
    echo "a" >> f.md; git add f.md; git commit -q -m "first"
    echo "b" >> f.md; git add f.md; git commit -q -m "second"
    git push -q origin wt/slot4
    # reset local to a single non-squash commit
    git reset -q --hard master
    echo "combined" >> f.md; git add f.md; git commit -q -m "Just a regular commit"

    run "$BREW_BASH" "$POST_SQUASH_SCRIPT" --detect-only
    [ "$status" -eq 0 ]
    [[ "$output" == *"SQUASH_PUSH=false"* ]]
    [[ "$output" == *"does not match land-prep squash pattern"* ]]
}

# ---------------------------------------------------------------------------
# 5. wt/* branch behind remote, land-prep squash subject → SQUASH_PUSH=true
#    (detect-only, no push)
# ---------------------------------------------------------------------------
@test "wt/* branch behind remote, land-prep subject: SQUASH_PUSH=true (detect-only)" {
    _setup_squash_divergence wt/slot4 2 0.3.46
    run "$BREW_BASH" "$POST_SQUASH_SCRIPT" --detect-only
    [ "$status" -eq 0 ]
    [[ "$output" == *"SQUASH_PUSH=true"* ]]
    [[ "$output" == *"AHEAD="* ]]
    [[ "$output" == *"BEHIND="* ]]
}

# ---------------------------------------------------------------------------
# 6. Full push mode: SQUASH_PUSH=true → pushes with --force-with-lease
# ---------------------------------------------------------------------------
@test "wt/* branch behind remote, land-prep subject: pushes and emits PUSH_STATUS=ok" {
    _setup_squash_divergence wt/slot4 2 0.3.99
    run "$BREW_BASH" "$POST_SQUASH_SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"SQUASH_PUSH=true"* ]]
    [[ "$output" == *"PUSH_STATUS=ok"* ]]
    # remote should now be at the squash commit
    local remote_sha local_sha
    remote_sha=$(git rev-parse origin/wt/slot4)
    local_sha=$(git rev-parse HEAD)
    [ "$remote_sha" = "$local_sha" ]
}

# ---------------------------------------------------------------------------
# 7. Various land-prep subject patterns are matched correctly
# ---------------------------------------------------------------------------
@test "subject 'Plan 2026-07-01-foo · Phase 3 — land 0.2.1' is detected" {
    git checkout -q -b wt/slot1 master
    echo "a" >> c.md; git add c.md; git commit -q -m "old"
    git push -q origin wt/slot1
    git reset -q --hard master
    echo "combined" >> c.md; git add c.md
    git commit -q -m "Plan 2026-07-01-foo · Phase 3 — land 0.2.1"

    run "$BREW_BASH" "$POST_SQUASH_SCRIPT" --detect-only
    [ "$status" -eq 0 ]
    [[ "$output" == *"SQUASH_PUSH=true"* ]]
}
