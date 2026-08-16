#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# bench-gitbug-cs.sh — parallel flock serialization + usage
# (Plan 2026-08-02-git-bug-cs-performance-analysis-and-store-access-audit, Phase 4).

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    SCRIPTS="$ROOT/.claude/scripts"
    BENCH="$SCRIPTS/bench-gitbug-cs.sh"
    HELPER="$(harness exec --path lib/gitbug-store-lock.sh)"
}

@test "bench usage documents --parallel" {
    run "$BREW_BASH" "$BENCH" --help
    [ "$status" -eq 0 ]
    [[ "$output" == *"--parallel"* ]]
    [[ "$output" == *"--workers"* ]]
}

@test "hermetic parallel with_store_lock serializes (no hang)" {
    LOCK="$(mktemp)"
    # Four concurrent holds of a short sleep under one lock file — must serialize.
    run env GITBUG_STORE_LOCK="$LOCK" "$BREW_BASH" -c '
        source "'"$HELPER"'"
        pids=()
        for i in 1 2 3 4; do
            with_store_lock sleep 0.05 &
            pids+=("$!")
        done
        for p in "${pids[@]}"; do
            wait "$p" || exit 1
        done
        flock -n "$GITBUG_STORE_LOCK" -c "echo released"
    '
    rm -f "$LOCK"
    [ "$status" -eq 0 ]
    [[ "$output" == *"released"* ]]
}

@test "usage documents --iters --multi --trace-file" {
    run "$BREW_BASH" "$BENCH" --help
    [ "$status" -eq 0 ]
    [[ "$output" == *"--iters"* ]]
    [[ "$output" == *"--multi"* ]]
    [[ "$output" == *"--trace-file"* ]]
}

@test "--iters 0 is rejected" {
    run "$BREW_BASH" "$BENCH" --iters 0
    [ "$status" -eq 1 ]
    [[ "$output" == *"--iters must be a positive integer"* ]]
}

@test "--multi 0 is rejected" {
    run "$BREW_BASH" "$BENCH" --multi 0
    [ "$status" -eq 1 ]
    [[ "$output" == *"--multi must be a positive integer"* ]]
}

@test "serial --iters 1 --multi 2 runs multi-same and multi-fresh sections" {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; } ||
        skip "git-bug not available"
    git for-each-ref --format='%(refname)' refs/bugs 2>/dev/null | grep -q . ||
        skip "empty bug store"
    run "$BREW_BASH" "$BENCH" --iters 1 --multi 2 --timeout 30
    [ "$status" -eq 0 ]
    [[ "$output" == *"multi-same-process"* ]]
    [[ "$output" == *"ONE with_store_lock wrapping M shows"* ]]
    [[ "$output" == *"multi-fresh-process"* ]]
    [[ "$output" == *"M processes × one locked show each"* ]]
    [[ "$output" == *"ok=2"* || "$output" == *"completed M=2"* ]]
}

@test "serial --iters 1 writes --trace-file when git-bug available" {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; } ||
        skip "git-bug not available"
    git for-each-ref --format='%(refname)' refs/bugs 2>/dev/null | grep -q . ||
        skip "empty bug store"
    local trace
    trace="$(mktemp)"
    run "$BREW_BASH" "$BENCH" --iters 1 --multi 1 --timeout 30 --trace-file "$trace"
    local st=$status
    [ -s "$trace" ]
    rm -f "$trace"
    [ "$st" -eq 0 ]
}

@test "live --parallel hang=0 when git-bug available" {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; } ||
        skip "git-bug not available"
    # Need at least one bug ref.
    git for-each-ref --format='%(refname)' refs/bugs 2>/dev/null | grep -q . ||
        skip "empty bug store"
    run "$BREW_BASH" "$BENCH" --parallel --workers 4 --ops 2 --timeout 60
    [ "$status" -eq 0 ]
    [[ "$output" == *"hang_count=0"* ]]
    [[ "$output" == *"parallel PASS"* ]]
}
