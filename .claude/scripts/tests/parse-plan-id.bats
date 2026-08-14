#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/parse-plan-id.sh — the dual-form plan-id resolver
# (Plan 3.8). Asserts that Dewey labels resolve exactly as before, date-slug
# labels resolve to a bare <slug>.md, malformed inputs are rejected, and the
# --slugify helper is deterministic.

setup() {
    SCRIPT="$(git rev-parse --show-toplevel)/.claude/scripts/parse-plan-id.sh"
}

# --- Dewey forms resolve as before (bare PlanN.md, no plans/ prefix) ---

@test "Dewey N → PlanN.md" {
    run "$BREW_BASH" "$SCRIPT" 3
    [ "$status" -eq 0 ]
    [[ "$output" == *"PLAN=3"* ]]
    [[ "$output" == *"PLAN_FILE=Plan3.md"* ]]
}

@test "Dewey N.M → PlanN.M.md" {
    run "$BREW_BASH" "$SCRIPT" 2.2
    [ "$status" -eq 0 ]
    [[ "$output" == *"PLAN=2.2"* ]]
    [[ "$output" == *"PLAN_FILE=Plan2.2.md"* ]]
}

@test "Dewey 3.5 → Plan3.5.md" {
    run "$BREW_BASH" "$SCRIPT" 3.5
    [ "$status" -eq 0 ]
    [[ "$output" == *"PLAN_FILE=Plan3.5.md"* ]]
}

@test "Dewey N.M.P → PlanN.M.P.md" {
    run "$BREW_BASH" "$SCRIPT" 2.1.3
    [ "$status" -eq 0 ]
    [[ "$output" == *"PLAN_FILE=Plan2.1.3.md"* ]]
}

# --- Date-slug forms resolve to a bare <slug>.md ---

@test "date-slug → <slug>.md (bare, no plans/ prefix)" {
    run "$BREW_BASH" "$SCRIPT" 2026-07-27-affine-traversal
    [ "$status" -eq 0 ]
    [[ "$output" == *"PLAN=2026-07-27-affine-traversal"* ]]
    [[ "$output" == *"PLAN_FILE=2026-07-27-affine-traversal.md"* ]]
}

@test "date-slug with digits in title → resolves" {
    run "$BREW_BASH" "$SCRIPT" 2026-01-01-plan-4a-followup
    [ "$status" -eq 0 ]
    [[ "$output" == *"PLAN_FILE=2026-01-01-plan-4a-followup.md"* ]]
}

# --- Malformed inputs are rejected (exit 1) ---

@test "malformed Dewey (3.x) → exit 1" {
    run "$BREW_BASH" "$SCRIPT" 3.x
    [ "$status" -eq 1 ]
}

@test "un-zero-padded date (2026-7-1-x) → exit 1" {
    run "$BREW_BASH" "$SCRIPT" 2026-7-1-x
    [ "$status" -eq 1 ]
}

@test "date with no title (2026-07-27) → exit 1" {
    run "$BREW_BASH" "$SCRIPT" 2026-07-27
    [ "$status" -eq 1 ]
}

@test "uppercase in slug title → exit 1" {
    run "$BREW_BASH" "$SCRIPT" 2026-07-27-Affine
    [ "$status" -eq 1 ]
}

@test "PlanN-style input (Plan3) → exit 1" {
    run "$BREW_BASH" "$SCRIPT" Plan3
    [ "$status" -eq 1 ]
}

@test "no argument → exit 1" {
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 1 ]
}

@test "too many arguments → exit 1" {
    run "$BREW_BASH" "$SCRIPT" 3 4
    [ "$status" -eq 1 ]
}

# --- slugify helper is deterministic and exact ---

@test "slugify lowercases and hyphenates spaces" {
    run "$BREW_BASH" "$SCRIPT" --slugify "Affine Traversal"
    [ "$status" -eq 0 ]
    [ "$output" = "affine-traversal" ]
}

@test "slugify collapses punctuation runs to a single hyphen" {
    run "$BREW_BASH" "$SCRIPT" --slugify "Lens/Prism: Mixed-Path!"
    [ "$status" -eq 0 ]
    [ "$output" = "lens-prism-mixed-path" ]
}

@test "slugify trims leading/trailing separators" {
    run "$BREW_BASH" "$SCRIPT" --slugify "  --Hello, World--  "
    [ "$status" -eq 0 ]
    [ "$output" = "hello-world" ]
}

@test "slugify preserves internal digits" {
    run "$BREW_BASH" "$SCRIPT" --slugify "Plan 3.8 Naming"
    [ "$status" -eq 0 ]
    [ "$output" = "plan-3-8-naming" ]
}

@test "slugify with wrong arg count → exit 1" {
    run "$BREW_BASH" "$SCRIPT" --slugify a b
    [ "$status" -eq 1 ]
}
