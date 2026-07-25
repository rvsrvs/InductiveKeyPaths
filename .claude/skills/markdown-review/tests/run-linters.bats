#!/usr/bin/env bats
# Tests for run-linters.sh — deterministic markdown lint runner.
#
# Fully hermetic: fixtures live under BATS_TMPDIR (outside the repo tree), so the
# suite never writes into tracked directories. Files outside the repo match only
# the `[*.md]` tier of .vale.ini, which enables Terminology (error) — enough to
# exercise both the pass path and the errors-only block path. The warning tiers
# (plans/**, .claude/skills/**) match by repo-relative path and so cannot be
# reached from an external fixture without polluting the repo; the errors-only
# behaviour is implemented by the `select(.Severity == "error")` jq filter in
# run-linters.sh and covered by the error/clean pair below.

setup() {
    REPO=$(git rev-parse --show-toplevel)
    SCRIPT="$REPO/.claude/skills/markdown-review/scripts/run-linters.sh"
    FIXDIR="$BATS_TMPDIR/mdrev-$$"
    mkdir -p "$FIXDIR"

    printf '# Title\n\nA clean note about InductiveKeyPath composition.\n' \
        >"$FIXDIR/clean.md"
    printf '# Title\n\nAn Inductive KeyPath composes with a lens.\n' \
        >"$FIXDIR/error.md"
}

teardown() {
    rm -rf "$FIXDIR"
}

@test "clean file passes with exit 0" {
    run bash "$SCRIPT" "$FIXDIR/clean.md"
    [ "$status" -eq 0 ]
}

@test "terminology error fails with exit 1" {
    run bash "$SCRIPT" "$FIXDIR/error.md"
    [ "$status" -eq 1 ]
    [[ "$output" == *"InductiveKeyPath"* ]]
}

@test "no markdown files (empty staged set) exits 0 with message" {
    # Throwaway git repo with an empty index exercises the staged-set branch.
    tmp="$BATS_TMPDIR/emptyrepo-$$"
    mkdir -p "$tmp"
    git -C "$tmp" init -q
    run bash -c "cd '$tmp' && bash '$SCRIPT'"
    rm -rf "$tmp"
    [ "$status" -eq 0 ]
    [[ "$output" == *"No markdown files to lint."* ]]
}
