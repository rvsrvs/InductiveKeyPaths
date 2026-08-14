#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Source contracts for issue-fix, issue-triage, issue-compliance-check,
# issue-fix-sweep, stop-review-sweep (mirrors JS run-tests.sh greps).

load 'lib/rhai-assert.bash'

@test "issue-fix: bugId guard and action error return" {
    local f
    f="$(rhai_file issue-fix)"
    assert_contains "$f" "args.bugId"
    assert_contains "$f" 'action: "error"'
    assert_contains "$f" "No bugId provided in args"
}

@test "issue-fix: fix success requires build, tests, and commit" {
    local f
    f="$(rhai_file issue-fix)"
    assert_contains "$f" "v.buildPassed == true"
    assert_contains "$f" "v.testsPassed == true"
    assert_contains "$f" "v.committed == true"
}

@test "issue-fix: failed impl/verify comment and do not close" {
    local f
    f="$(rhai_file issue-fix)"
    assert_contains "$f" "Do NOT close it"
    assert_contains "$f" "left open for manual follow-up"
    assert_contains "$f" "issue-review.sh"
    assert_contains "$f" "--close"
}

@test "issue-fix: Read Assess Fix Record phases" {
    local f
    f="$(rhai_file issue-fix)"
    assert_contains "$f" 'phase("Read")'
    assert_contains "$f" 'phase("Assess")'
    assert_contains "$f" 'phase("Fix")'
    assert_contains "$f" 'phase("Record")'
}

@test "issue-triage: Mode 1 and Mode 2 plus kind:bug enumerate" {
    local f
    f="$(rhai_file issue-triage)"
    assert_contains "$f" "args.bugIds"
    assert_contains "$f" "is_mode2"
    assert_contains "$f" "plan-bug-enumerate.sh"
    assert_contains "$f" "--kind bug"
    assert_contains "$f" "plan-bug-set-priority.sh"
    assert_contains "$f" "triage-cache-write.sh"
    assert_contains "$f" "P0-P3 Severity"
}

@test "issue-triage: Mode 1 filters untagged unless args.all" {
    local f
    f="$(rhai_file issue-triage)"
    assert_contains "$f" "args.all"
    assert_contains "$f" "priority:P0"
    assert_contains "$f" "triage-cache.jsonl"
}

@test "issue-compliance-check: three fields and idempotent labels" {
    local f
    f="$(rhai_file issue-compliance-check)"
    assert_contains "$f" "Owner:"
    assert_contains "$f" "Resolution:"
    assert_contains "$f" "horizon:"
    assert_contains "$f" "needs-actionability"
    assert_contains "$f" "compliance-ok"
    assert_contains "$f" "already-flagged"
    assert_contains "$f" "already-ok"
    assert_contains "$f" "gitbug-store-lock.sh"
}

@test "issue-fix-sweep: comma-safe awk, --kind bug, args.priority, bugs return" {
    local f
    f="$(rhai_file issue-fix-sweep)"
    assert_contains "$f" 'match($3, /priority:(P[0-3])/'
    assert_contains "$f" "plan-bug-enumerate.sh"
    assert_contains "$f" "--kind bug"
    assert_contains "$f" "args.priority"
    assert_contains "$f" "bugs:"
    assert_lacks "$f" "report:"
}

@test "stop-review-sweep: completeness only, gate, close vs needs-review" {
    local f
    f="$(rhai_file stop-review-sweep)"
    assert_contains "$f" "(completeness)"
    assert_contains "$f" "phase-commit-gate.sh"
    assert_contains "$f" "needs-review"
    assert_contains "$f" "status close"
    assert_contains "$f" "Do not close scope"
}
