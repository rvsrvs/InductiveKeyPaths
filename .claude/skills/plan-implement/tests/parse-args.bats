#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/skills/plan-implement/scripts/parse-args.sh — the argument
# parser for /plan-implement. Regression focus (git-bug 191d19a): PLAN_FILE must
# be resolved through the canonical dual-form resolver, so a date-slug label
# yields a bare <slug>.md (NO "Plan" prefix) while a Dewey label still yields
# PlanN.md. Also covers flag parsing, defaults, and malformed invocations.

setup() {
    SCRIPT="$(git rev-parse --show-toplevel)/.claude/skills/plan-implement/scripts/parse-args.sh"
}

# --- PLAN_FILE resolution: the 191d19a regression ---

@test "date-slug → bare <slug>.md (no Plan prefix)" {
    run "$BREW_BASH" "$SCRIPT" 2026-07-28-plans-as-a-git-bug-backed-crdt-dag
    [ "$status" -eq 0 ]
    [[ "$output" == *"PLAN=2026-07-28-plans-as-a-git-bug-backed-crdt-dag"* ]]
    [[ "$output" == *"PLAN_FILE=2026-07-28-plans-as-a-git-bug-backed-crdt-dag.md"* ]]
    # The historical bug produced a "Plan"-prefixed name — assert it is gone.
    [[ "$output" != *"PLAN_FILE=Plan2026-"* ]]
}

@test "Dewey label → PlanN.md (back-compat preserved)" {
    run "$BREW_BASH" "$SCRIPT" 2.5
    [ "$status" -eq 0 ]
    [[ "$output" == *"PLAN=2.5"* ]]
    [[ "$output" == *"PLAN_FILE=Plan2.5.md"* ]]
}

# --- Defaults ---

@test "no flags → default flag values" {
    run "$BREW_BASH" "$SCRIPT" 2.5
    [ "$status" -eq 0 ]
    [[ "$output" == *"END_PHASE=''"* ]]
    [[ "$output" == *"PAUSE_BEFORE_PR=false"* ]]
    [[ "$output" == *"PAUSE_BEFORE_MERGE=false"* ]]
    [[ "$output" == *"RESUME_RUN_ID=''"* ]]
}

# --- Flag parsing ---

@test "--end-phase captures its value" {
    run "$BREW_BASH" "$SCRIPT" 2.5 --end-phase 3
    [ "$status" -eq 0 ]
    [[ "$output" == *"END_PHASE=3"* ]]
}

@test "--pause-before-pr sets the flag true" {
    run "$BREW_BASH" "$SCRIPT" 2.5 --pause-before-pr
    [ "$status" -eq 0 ]
    [[ "$output" == *"PAUSE_BEFORE_PR=true"* ]]
}

@test "--pause-before-merge sets the flag true" {
    run "$BREW_BASH" "$SCRIPT" 2.5 --pause-before-merge
    [ "$status" -eq 0 ]
    [[ "$output" == *"PAUSE_BEFORE_MERGE=true"* ]]
}

@test "--resume captures the run id" {
    run "$BREW_BASH" "$SCRIPT" 2.5 --resume wf_abc123
    [ "$status" -eq 0 ]
    [[ "$output" == *"RESUME_RUN_ID=wf_abc123"* ]]
}

@test "all flags together parse independently" {
    run "$BREW_BASH" "$SCRIPT" 2026-07-28-a-slug --end-phase 2 --pause-before-pr --pause-before-merge --resume wf_x
    [ "$status" -eq 0 ]
    [[ "$output" == *"PLAN_FILE=2026-07-28-a-slug.md"* ]]
    [[ "$output" == *"END_PHASE=2"* ]]
    [[ "$output" == *"PAUSE_BEFORE_PR=true"* ]]
    [[ "$output" == *"PAUSE_BEFORE_MERGE=true"* ]]
    [[ "$output" == *"RESUME_RUN_ID=wf_x"* ]]
}

# --- Malformed invocations ---

@test "no argument → friendly error, exit 1" {
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"PLAN argument required"* ]]
}

@test "leading flag with no PLAN → exit 1" {
    run "$BREW_BASH" "$SCRIPT" --end-phase 3
    [ "$status" -eq 1 ]
    [[ "$output" == *"PLAN argument required"* ]]
}

@test "unknown flag → exit 1" {
    run "$BREW_BASH" "$SCRIPT" 2.5 --bogus
    [ "$status" -eq 1 ]
    [[ "$output" == *"Unknown arg"* ]]
}

@test "malformed plan id → resolver rejection propagates (exit 1)" {
    # set -euo pipefail makes the resolver's exit-1 propagate out of the
    # PLAN_FILE command substitution, so a bad label fails loudly here rather
    # than silently emitting a garbage filename.
    run "$BREW_BASH" "$SCRIPT" 3.x
    [ "$status" -eq 1 ]
}
