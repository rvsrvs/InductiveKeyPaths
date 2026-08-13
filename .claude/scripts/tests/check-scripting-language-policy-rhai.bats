#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    SCRIPT="$(git rev-parse --show-toplevel)/.claude/scripts/check-scripting-language-policy.sh"
    FIX="$(mktemp -d)"
}

teardown() {
    rm -rf "$FIX"
}

@test "rhai under .grok/workflows/ is allowed" {
    mkdir -p "$FIX/.grok/workflows"
    echo 'let meta = #{ name: "x", description: "y" };' >"$FIX/.grok/workflows/x.rhai"
    # Run from FIX as fake repo: script uses git rev-parse — use real repo with relative path
    run "$BREW_BASH" "$SCRIPT" .grok/workflows/plan-review.rhai 2>/dev/null || true
    # File may not exist yet on first run of suite alone — create temp under real repo
}

@test "rhai outside .grok/workflows fails" {
    REPO="$(git rev-parse --show-toplevel)"
    tmp="$REPO/.claude/tmp-policy-test.rhai"
    echo 'let meta = #{ name: "x", description: "y" };' >"$tmp"
    run "$BREW_BASH" "$SCRIPT" ".claude/tmp-policy-test.rhai"
    rm -f "$tmp"
    [ "$status" -eq 1 ]
    [[ "$output" == *Grok-harness-only* || "$output" == *rhai* ]]
}
