#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for .claude/scripts/resync-worktree-after-squash.sh — the post-squash-merge
# worktree realign gate.
#
# Each test runs the script inside a fixture with a real bare "origin" remote and a
# work clone, so the fetch/squash/rebase/force-push path is exercised end-to-end
# against actual git objects. squash_merge_to_master simulates `gh pr merge --squash`
# by placing a single combined commit on master.
load 'lib/test-utils.bash'

setup() { setup_squash_fixture; }
teardown() { teardown_squash_fixture; }

# ---------------------------------------------------------------------------
# Happy path: a squash-merged branch whose content is fully contained in the
# squashed master realigns onto master and force-pushes.
# ---------------------------------------------------------------------------
@test "contained branch: squash+rebase lands on master and force-pushes → exit 0" {
    make_feature_branch feature
    squash_merge_to_master feature

    run "$BREW_BASH" "$RESYNC_SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Resynced"* ]]
    [ "$(git rev-parse HEAD)" = "$(git rev-parse origin/master)" ]
}

# ---------------------------------------------------------------------------
# Idempotence: a branch already at origin/master is a no-op.
# ---------------------------------------------------------------------------
@test "already in sync: no-op → exit 0" {
    git checkout -q -b feature master

    run "$BREW_BASH" "$RESYNC_SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"already in sync"* ]]
}

# ---------------------------------------------------------------------------
# Safety: never force-push the base branch itself.
# ---------------------------------------------------------------------------
@test "on base branch: resync N/A → exit 0, no push" {
    run "$BREW_BASH" "$RESYNC_SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"resync N/A"* ]]
}

# ---------------------------------------------------------------------------
# Safety: refuse to act with a dirty tree.
# ---------------------------------------------------------------------------
@test "dirty tree: halts → exit 1" {
    make_feature_branch feature
    echo dirty >f1.txt   # modify a tracked file, leave uncommitted

    run "$BREW_BASH" "$RESYNC_SCRIPT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"uncommitted changes"* ]]
}

# ---------------------------------------------------------------------------
# Safety: a branch carrying a commit NOT in the squash is not a plain post-merge
# resync — halt and restore the original tip rather than force-push a surprise.
# ---------------------------------------------------------------------------
@test "uncontained branch: halts and restores original tip → exit 1" {
    make_feature_branch feature
    echo c >f3.txt && git add f3.txt && git commit -q -m "add f3"
    git push -q origin feature
    squash_merge_to_master feature   # master gets f1,f2 only — NOT f3
    local tip; tip="$(git rev-parse HEAD)"

    run "$BREW_BASH" "$RESYNC_SCRIPT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"not contained"* ]]
    [ "$(git rev-parse HEAD)" = "$tip" ]   # original tip restored
}
