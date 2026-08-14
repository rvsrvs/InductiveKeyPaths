#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Source contracts for plan-implement, plan-review, plan-review-complete.

load 'lib/rhai-assert.bash'

@test "plan-implement: missing plan is DISCOVER_ERROR; no retired ledger" {
    local f
    f="$(rhai_file plan-implement)"
    assert_contains "$f" 'status: "DISCOVER_ERROR"'
    assert_contains "$f" "args.plan"
    assert_contains "$f" "parse-plan-id.sh"
    assert_contains "$f" "phase-implement"
    assert_contains "$f" "Do not push master"
    assert_lacks "$f" ".claude/progress"
}

@test "plan-implement: COMPLETE return and agent-error paths" {
    local f
    f="$(rhai_file plan-implement)"
    assert_contains "$f" 'status: "COMPLETE"'
    assert_contains "$f" 'status: "AGENT_ERROR"'
    assert_contains "$f" "isFinalPhase"
}

@test "plan-review: planFile guard, six dimensions, actionability fields" {
    local f
    f="$(rhai_file plan-review)"
    assert_contains "$f" "planFile argument is absent"
    assert_contains "$f" 'status: "DISCOVER_ERROR"'
    assert_contains "$f" "fan six evaluation dimensions"
    assert_contains "$f" 'key: "structure"'
    assert_contains "$f" "resolutionPath"
    assert_contains "$f" "deferHorizon"
    assert_contains "$f" "owner"
}

@test "plan-review-complete: planFile required; apply guard is apply only" {
    local f
    f="$(rhai_file plan-review-complete)"
    assert_contains "$f" "planFile is required"
    assert_contains "$f" 'status: "DISCOVER_ERROR"'
    assert_contains "$f" "!apply_findings"
    assert_lacks "$f" "findings.length"
    assert_contains "$f" "Findings were already applied by the caller"
    assert_contains "$f" "plan-reimport.sh"
    assert_contains "$f" "parallel("
    assert_contains "$f" "Do not stage plans/INDEX.md"
}
