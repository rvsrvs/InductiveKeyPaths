#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for context-size.sh — the advisory wc-based standing-context size estimator
# (coding-standards -> references/context/01-ContextEngineering.md §18.4).
#
# Fully hermetic: the fixture lives under BATS_TMPDIR (outside the repo tree) so the
# suite never writes into tracked directories. The line count is asserted EXACTLY;
# the token estimate is a chars/4 heuristic and is asserted within a documented
# tolerance (the fixture's exact chars/4 value, since the divisor is deterministic).

setup() {
    REPO=$(git rev-parse --show-toplevel)
    SCRIPT="$REPO/.claude/skills/context-review/scripts/context-size.sh"
    FIXDIR="$BATS_TMPDIR/ctxsize-$$"
    mkdir -p "$FIXDIR"

    # 5 lines, known char count. Each line below plus its newline:
    #   "alpha\n"   = 6   "beta\n"    = 5   "gamma\n"   = 6
    #   "delta\n"   = 6   "epsilon\n" = 8   => 31 chars, 31/4 = 7 tokens.
    FIX="$FIXDIR/fixture.txt"
    printf 'alpha\nbeta\ngamma\ndelta\nepsilon\n' >"$FIX"
}

teardown() {
    rm -rf "$FIXDIR"
}

@test "whole file reports exact line count and estimated tokens" {
    run "$BREW_BASH" "$SCRIPT" "$FIX"
    [ "$status" -eq 0 ]
    [[ "$output" == *"5 lines"* ]]
    # 31 chars / 4 = 7 tokens (integer division).
    [[ "$output" == *"~7 tokens (est.)"* ]]
    [[ "$output" == *"(est.)"* ]]
}

@test "line range restricts the count to the inclusive window" {
    run "$BREW_BASH" "$SCRIPT" "$FIX" 2 4
    [ "$status" -eq 0 ]
    # beta, gamma, delta => 3 lines; "beta\ngamma\ndelta\n" = 17 chars, 17/4 = 4 tokens.
    [[ "$output" == *"[2,4]"* ]]
    [[ "$output" == *"3 lines"* ]]
    [[ "$output" == *"~4 tokens (est.)"* ]]
}

@test "single-line range reports 1 line" {
    run "$BREW_BASH" "$SCRIPT" "$FIX" 1 1
    [ "$status" -eq 0 ]
    [[ "$output" == *"1 lines"* ]]
}

@test "missing file never blocks: exit 0 with a zero estimate" {
    run "$BREW_BASH" "$SCRIPT" "$FIXDIR/does-not-exist.txt"
    [ "$status" -eq 0 ]
    [[ "$output" == *"not found"* ]]
    [[ "$output" == *"0 lines"* ]]
}

@test "invalid range never blocks: exit 0 with a zero estimate" {
    run "$BREW_BASH" "$SCRIPT" "$FIX" 5 3
    [ "$status" -eq 0 ]
    [[ "$output" == *"invalid range"* ]]
    [[ "$output" == *"0 lines"* ]]
}

@test "wrong argument count never blocks: exit 0" {
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
}
