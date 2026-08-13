#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for parse-args.sh — Dewey and date-slug plan label support.

SCRIPT="$(cd "$(dirname "$BATS_TEST_FILENAME")/../scripts" && pwd)/parse-args.sh"

# --- Dewey single-arg form ---

@test "Dewey single-arg: 2-1 → PLAN=2 PHASE=1" {
    run /opt/homebrew/bin/bash "$SCRIPT" "2-1"
    [ "$status" -eq 0 ]
    [[ "$output" == *"PLAN=2"* ]]
    [[ "$output" == *"PHASE=1"* ]]
}

@test "Dewey single-arg: 2.1-1 → PLAN=2.1 PHASE=1" {
    run /opt/homebrew/bin/bash "$SCRIPT" "2.1-1"
    [ "$status" -eq 0 ]
    [[ "$output" == *"PLAN=2.1"* ]]
    [[ "$output" == *"PHASE=1"* ]]
}

@test "Dewey single-arg: 2.1-1.2 → PLAN=2.1 PHASE=1.2" {
    run /opt/homebrew/bin/bash "$SCRIPT" "2.1-1.2"
    [ "$status" -eq 0 ]
    [[ "$output" == *"PLAN=2.1"* ]]
    [[ "$output" == *"PHASE=1.2"* ]]
}

# --- Dewey two-arg form ---

@test "Dewey two-arg: 2.1 1.2 → PLAN=2.1 PHASE=1.2" {
    run /opt/homebrew/bin/bash "$SCRIPT" "2.1" "1.2"
    [ "$status" -eq 0 ]
    [[ "$output" == *"PLAN=2.1"* ]]
    [[ "$output" == *"PHASE=1.2"* ]]
}

# --- Date-slug single-arg form ---

@test "date-slug single-arg: 2026-08-08-session-stats-1 → correct PLAN and PHASE" {
    run /opt/homebrew/bin/bash "$SCRIPT" "2026-08-08-session-stats-1"
    [ "$status" -eq 0 ]
    [[ "$output" == *"PLAN=2026-08-08-session-stats"* ]]
    [[ "$output" == *"PHASE=1"* ]]
}

@test "date-slug single-arg: 2026-08-08-session-stats-1.2 → PHASE=1.2" {
    run /opt/homebrew/bin/bash "$SCRIPT" "2026-08-08-session-stats-1.2"
    [ "$status" -eq 0 ]
    [[ "$output" == *"PLAN=2026-08-08-session-stats"* ]]
    [[ "$output" == *"PHASE=1.2"* ]]
}

@test "date-slug single-arg: multi-word slug with phase 10" {
    run /opt/homebrew/bin/bash "$SCRIPT" "2026-07-30-plan-tracking-store-health-10"
    [ "$status" -eq 0 ]
    [[ "$output" == *"PLAN=2026-07-30-plan-tracking-store-health"* ]]
    [[ "$output" == *"PHASE=10"* ]]
}

# --- Date-slug two-arg form ---

@test "date-slug two-arg: slug and phase as separate args" {
    run /opt/homebrew/bin/bash "$SCRIPT" "2026-08-08-session-stats" "1"
    [ "$status" -eq 0 ]
    [[ "$output" == *"PLAN=2026-08-08-session-stats"* ]]
    [[ "$output" == *"PHASE=1"* ]]
}

@test "date-slug two-arg: sub-phase 1.2" {
    run /opt/homebrew/bin/bash "$SCRIPT" "2026-08-08-session-stats" "1.2"
    [ "$status" -eq 0 ]
    [[ "$output" == *"PLAN=2026-08-08-session-stats"* ]]
    [[ "$output" == *"PHASE=1.2"* ]]
}

# --- Error cases ---

@test "exits 1 with no arguments" {
    run /opt/homebrew/bin/bash "$SCRIPT"
    [ "$status" -eq 1 ]
}

@test "exits 1 when PHASE is not a number in two-arg form" {
    run /opt/homebrew/bin/bash "$SCRIPT" "2026-08-08-session-stats" "one"
    [ "$status" -eq 1 ]
}

@test "exits 1 for three arguments" {
    run /opt/homebrew/bin/bash "$SCRIPT" "2.1" "1" "extra"
    [ "$status" -eq 1 ]
}
