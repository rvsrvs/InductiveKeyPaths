#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Static source-assertion tests for .claude/workflows/plan-review-complete.js.
#
# These tests verify contracts that must hold for the workflow to behave correctly —
# they grep the JS source rather than executing it (the workflow dialect cannot be
# run with node directly). This is the standard pattern for workflow contract tests
# in this repo (see js-syntax-gate.bats for the parse gate; these are a layer above).
#
# Contracts checked:
#   PARSE         — node --check (via js-syntax-gate.sh) passes
#   GUARD         — absent planFile → DISCOVER_ERROR early-return
#   FAN-OUT       — parallel() called for design-concern filing
#   SCHEMA        — APPLY_SCHEMA with required fields (applied, skipped, committed)
#   SYNC          — plan-reimport.sh invoked in the apply agent prompt
#   STATUS        — COMPLETE status returned on happy path
#   META          — name and both phase titles present in meta block

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    WF="$ROOT/.claude/workflows/plan-review-complete.js"
    GATE="$ROOT/.claude/scripts/js-syntax-gate.sh"
}

# ---------------------------------------------------------------------------
# Parse gate
# ---------------------------------------------------------------------------

@test "plan-review-complete.js passes node --check (js-syntax-gate)" {
    run "$BREW_BASH" "$GATE" "$WF"
    [ "$status" -eq 0 ]
}

# ---------------------------------------------------------------------------
# Guard: absent planFile → DISCOVER_ERROR
# ---------------------------------------------------------------------------

@test "source guards against absent planFile with DISCOVER_ERROR" {
    grep -q "DISCOVER_ERROR" "$WF"
}

@test "source checks planFile before dispatching agents" {
    grep -q "planFile is required" "$WF"
}

# ---------------------------------------------------------------------------
# Fan-out: parallel() used for design-concern filing
# ---------------------------------------------------------------------------

@test "source uses parallel() for design-concern fan-out" {
    grep -q "parallel(" "$WF"
}

@test "source maps designConcerns into parallel agent calls" {
    grep -q "designConcerns.map" "$WF"
}

# ---------------------------------------------------------------------------
# Schema: APPLY_SCHEMA has all required fields
# ---------------------------------------------------------------------------

@test "source defines APPLY_SCHEMA" {
    grep -q "APPLY_SCHEMA" "$WF"
}

@test "APPLY_SCHEMA requires 'applied' field" {
    grep -q "applied" "$WF"
}

@test "APPLY_SCHEMA requires 'skipped' field" {
    grep -q "skipped" "$WF"
}

@test "APPLY_SCHEMA requires 'committed' field" {
    grep -q "committed" "$WF"
}

# ---------------------------------------------------------------------------
# Sync: plan-reimport.sh referenced in the apply agent prompt
# ---------------------------------------------------------------------------

@test "source references plan-reimport.sh in the apply agent prompt" {
    grep -q "plan-reimport.sh" "$WF"
}

# ---------------------------------------------------------------------------
# Status returns
# ---------------------------------------------------------------------------

@test "source returns COMPLETE status on the happy path" {
    grep -q "'COMPLETE'" "$WF"
}

@test "source returns APPLY_ERROR status on agent failure" {
    grep -q "'APPLY_ERROR'" "$WF"
}

# ---------------------------------------------------------------------------
# Meta block contracts
# ---------------------------------------------------------------------------

@test "meta.name is 'plan-review-complete'" {
    grep -q "name: 'plan-review-complete'" "$WF"
}

@test "meta has a 'File' phase" {
    grep -q "title: 'File'" "$WF"
}

@test "meta has an 'Apply' phase" {
    grep -q "title: 'Apply'" "$WF"
}
