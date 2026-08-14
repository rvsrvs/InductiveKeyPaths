#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Source contracts for session-audit, session-refine, skill-review, wiki-audit,
# workflow-create.

load 'lib/rhai-assert.bash'

@test "session-audit: Gather then Analyze; transcript flags" {
    local f
    f="$(rhai_file session-audit)"
    assert_contains "$f" 'phase("Gather")'
    assert_contains "$f" 'phase("Analyze")'
    assert_contains "$f" "args.transcript"
    assert_contains "$f" "args.sessionId"
    assert_contains "$f" "skillGaps"
}

@test "session-refine: Gather then Synthesize; proposals schema" {
    local f
    f="$(rhai_file session-refine)"
    assert_contains "$f" 'title: "Gather"'
    assert_contains "$f" 'title: "Synthesize"'
    assert_contains "$f" "proposals"
    assert_contains "$f" "CAPTURE"
}

@test "skill-review: Signals Review Synthesize and args.target" {
    local f
    f="$(rhai_file skill-review)"
    assert_contains "$f" 'phase("Signals")'
    assert_contains "$f" "args.target"
    assert_contains "$f" "skill-signals"
    assert_contains "$f" "verdict"
}

@test "wiki-audit: report-only and never writes" {
    local f
    f="$(rhai_file wiki-audit)"
    assert_contains "$f" "REPORT-ONLY"
    assert_contains "$f" "Do NOT write or delete"
    assert_contains "$f" 'phase("Discover")'
    assert_contains "$f" 'phase("Verify")'
    assert_contains "$f" 'phase("Synthesize")'
    assert_contains "$f" "mustFixCount"
}

@test "workflow-create: Author Review Wrap and shape gate" {
    local f
    f="$(rhai_file workflow-create)"
    assert_contains "$f" 'title: "Author"'
    assert_contains "$f" 'title: "Review"'
    assert_contains "$f" 'title: "Wrap"'
    assert_contains "$f" "isWorkflowShaped"
}
