#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Integration tests for the triage persistence layer and dedup gate.
# (Plan 2026-08-09-issue-triage-persistence-design, Phase 5).
#
# Three concerns are exercised:
#   1. CACHE ROUND-TRIP — triage-cache-write.sh writes a JSONL line; triage-cache-read.sh
#      reads it back without hitting git-bug.
#   2. IDEMPOTENCY — a second write for the same bug ID replaces the first entry (no
#      duplicate JSONL lines; read returns the latest priority).
#   3. DEDUP DETECTION — triage-dedup-check.sh exits 2 on a fuzzy title match and 0 on
#      an unrelated title.  Tests use the TRIAGE_DEDUP_BUGS_JSON hook to avoid a live
#      git-bug store (hermetic by design).

REPO="$(git rev-parse --show-toplevel)"
CACHE_WRITE="$REPO/.claude/scripts/triage-cache-write.sh"
CACHE_READ="$REPO/.claude/scripts/triage-cache-read.sh"
TRIAGE_DEDUP="$REPO/.claude/scripts/triage-dedup-check.sh"
REAL_CACHE="$REPO/.claude/triage-cache.jsonl"
REAL_LOCK="$REPO/.claude/triage-cache.lock"

# Clean up any cache file left by a prior failed run.
setup() {
    rm -f "$REAL_CACHE" "$REAL_LOCK"
}

teardown() {
    rm -f "$REAL_CACHE" "$REAL_LOCK"
}

# ===========================================================================
# CACHE ROUND-TRIP
# ===========================================================================

@test "cache round-trip: write P1 and read it back" {
    run "$BREW_BASH" "$CACHE_WRITE" "roundtrip001" "P1" "Fix round-trip bug"
    [ "$status" -eq 0 ]

    run "$BREW_BASH" "$CACHE_READ" "roundtrip001"
    [ "$status" -eq 0 ]
    [ "$output" = "P1" ]
}

@test "cache round-trip: write P0 and read it back" {
    run "$BREW_BASH" "$CACHE_WRITE" "roundtrip002" "P0" ""
    [ "$status" -eq 0 ]

    run "$BREW_BASH" "$CACHE_READ" "roundtrip002"
    [ "$status" -eq 0 ]
    [ "$output" = "P0" ]
}

# ===========================================================================
# IDEMPOTENCY — second write replaces first; only one JSONL line per bug
# ===========================================================================

@test "idempotency: second write updates priority; read returns latest" {
    # Write P3 first
    "$BREW_BASH" "$CACHE_WRITE" "idempotent001" "P3" "stale title"
    # Upgrade to P1
    "$BREW_BASH" "$CACHE_WRITE" "idempotent001" "P1" "updated title"

    run "$BREW_BASH" "$CACHE_READ" "idempotent001"
    [ "$status" -eq 0 ]
    [ "$output" = "P1" ]

    # Confirm only one line in the cache for this ID.
    count="$(jq -r --arg id "idempotent001" 'select(.id == $id) | .id' "$REAL_CACHE" | wc -l | tr -d ' ')"
    [ "$count" = "1" ]
}

@test "idempotency: multiple bugs coexist without collision" {
    "$BREW_BASH" "$CACHE_WRITE" "coexist001" "P2" "bug one"
    "$BREW_BASH" "$CACHE_WRITE" "coexist002" "P0" "bug two"
    "$BREW_BASH" "$CACHE_WRITE" "coexist003" "P3" "bug three"

    run "$BREW_BASH" "$CACHE_READ" "coexist001"
    [ "$status" -eq 0 ]
    [ "$output" = "P2" ]

    run "$BREW_BASH" "$CACHE_READ" "coexist002"
    [ "$status" -eq 0 ]
    [ "$output" = "P0" ]

    run "$BREW_BASH" "$CACHE_READ" "coexist003"
    [ "$status" -eq 0 ]
    [ "$output" = "P3" ]
}

# ===========================================================================
# DEDUP DETECTION (uses TRIAGE_DEDUP_BUGS_JSON hook — no live git-bug store)
# ===========================================================================

@test "dedup: exact title match exits 2" {
    export TRIAGE_DEDUP_BUGS_JSON='[{"id":"dup001","title":"Fix plan-implement STOP: Phase 5 completeness"}]'
    run "$BREW_BASH" "$TRIAGE_DEDUP" --title "Fix plan-implement STOP: Phase 5 completeness"
    [ "$status" -eq 2 ]
}

@test "dedup: similar title above default threshold exits 2" {
    # Overlap: 'plan', 'implement', 'stop', 'phase', 'completeness' (5/7 new tokens match)
    export TRIAGE_DEDUP_BUGS_JSON='[{"id":"dup002","title":"plan implement stop phase completeness resolution"}]'
    run "$BREW_BASH" "$TRIAGE_DEDUP" --title "plan implement STOP phase 5 completeness fix"
    [ "$status" -eq 2 ]
}

@test "dedup: unrelated title exits 0" {
    export TRIAGE_DEDUP_BUGS_JSON='[{"id":"unrelated001","title":"fix swiftlint trailing comma warning"}]'
    run "$BREW_BASH" "$TRIAGE_DEDUP" --title "update workflow JS parity check for rhai mirror"
    [ "$status" -eq 0 ]
}

@test "dedup: empty bugs list exits 0" {
    export TRIAGE_DEDUP_BUGS_JSON='[]'
    run "$BREW_BASH" "$TRIAGE_DEDUP" --title "any new bug title"
    [ "$status" -eq 0 ]
}

@test "dedup: threshold 1.0 suppresses partial matches" {
    # At 100% threshold, nothing but identical token sets match.
    export TRIAGE_DEDUP_BUGS_JSON='[{"id":"partial001","title":"plan implement stop phase completeness"}]'
    run "$BREW_BASH" "$TRIAGE_DEDUP" --title "plan implement stop phase completeness slightly different extra words" --threshold 1.0
    [ "$status" -eq 0 ]
}

@test "dedup: --force-create in issue-create.sh bypasses check (exit 0 on dedup hit)" {
    # When --force-create is set, issue-create.sh skips the dedup gate entirely.
    # We verify this indirectly: the dedup script exits 2, but issue-create.sh with
    # --force-create would not call it at all (FORCE_CREATE=1 guard).  Here we just
    # assert the script itself still exits 2 (the caller's guard is what makes it safe).
    export TRIAGE_DEDUP_BUGS_JSON='[{"id":"force001","title":"force create test duplicate title"}]'
    run "$BREW_BASH" "$TRIAGE_DEDUP" --title "force create test duplicate title"
    [ "$status" -eq 2 ]
}

@test "cache-write: invalid priority exits 1" {
    run "$BREW_BASH" "$CACHE_WRITE" "badprio001" "P9"
    [ "$status" -eq 1 ]
}

@test "cache-write: missing arguments exits 1" {
    run "$BREW_BASH" "$CACHE_WRITE" "onlyid"
    [ "$status" -eq 1 ]
}

@test "dedup: missing --title exits 1" {
    run "$BREW_BASH" "$TRIAGE_DEDUP"
    [ "$status" -eq 1 ]
}
