#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for session-skill-audit.sh grep pipeline
# Focus: the three-filter pipeline that extracts skill tokens from git-log output
#   filter 1: grep -v '://'      (suppress URL lines)
#   filter 2: grep -v '\.claude/' (suppress .claude/ path lines — bug c90dec7e fix)
#   filter 3: grep -oE '(^| )/([a-z][-a-z]+)' | grep -oE '/[a-z][-a-z]+'
#
# Tests use printf to simulate git-log output and pipe through the same pipeline.

# Shared pipeline under test
run_pipeline() {
    # Mirrors lines 66-69 of session-skill-audit.sh (after c90dec7e fix)
    printf '%s\n' "$@" |
        grep -v '://' |
        grep -v '\.claude/' |
        grep -oE '(^| )/([a-z][-a-z]+)' | grep -oE '/[a-z][-a-z]+' |
        sort | uniq -c | sort -rn
}

# Unfixed pipeline (no .claude/ filter) — kept for regression documentation
run_pipeline_unfixed() {
    printf '%s\n' "$@" |
        grep -v '://' |
        grep -oE '(^| )/([a-z][-a-z]+)' | grep -oE '/[a-z][-a-z]+' |
        sort | uniq -c | sort -rn
}

# ---------------------------------------------------------------------------
# 1. False-positive document (unfixed pipeline)
# ---------------------------------------------------------------------------
@test "UNFIXED: .claude/scripts path component leaks as skill token" {
    # A line where a sub-path like /skills appears space-preceded within a .claude/ context,
    # e.g. "Updated .claude/skills and /workflows to fix routing"
    # The unfixed pipeline extracts /skills and /workflows as false skill tokens
    result="$(run_pipeline_unfixed "Updated .claude/skills and /workflows to fix routing")"
    # Without the fix, /workflows is extracted as a skill token (it follows a space)
    echo "$result" | grep -q '/workflows'
}

# ---------------------------------------------------------------------------
# 2-5. Regression tests (fixed pipeline must suppress .claude/ lines)
# ---------------------------------------------------------------------------
@test "FIX: .claude/scripts path is suppressed" {
    result="$(run_pipeline "Added grep -v in .claude/scripts/session-skill-audit.sh")"
    # /scripts must NOT appear
    ! echo "$result" | grep -q '/scripts'
}

@test "FIX: .claude/skills path is suppressed" {
    result="$(run_pipeline "Updated .claude/skills/plan-implement/SKILL.md")"
    ! echo "$result" | grep -q '/skills'
    ! echo "$result" | grep -q '/plan-implement'
}

@test "FIX: .claude/workflows path is suppressed" {
    result="$(run_pipeline "Promoted .claude/workflows/my-workflow.js")"
    ! echo "$result" | grep -q '/workflows'
    ! echo "$result" | grep -q '/my-workflow'
}

@test "FIX: mixed line with real skill token AND .claude/ path is fully suppressed" {
    # A line like "ran /code-review against .claude/skills/foo" has a real skill token
    # but the whole line must be dropped because it contains .claude/
    result="$(run_pipeline "ran /code-review against .claude/skills/foo")"
    ! echo "$result" | grep -q '/code-review'
}

# ---------------------------------------------------------------------------
# 6-10. Positive-case tests (genuine skill invocations still counted)
# ---------------------------------------------------------------------------
@test "POSITIVE: plain skill invocation is counted" {
    result="$(run_pipeline "Used /plan-implement to drive the phase")"
    echo "$result" | grep -q '/plan-implement'
}

@test "POSITIVE: skill at line start is counted" {
    result="$(run_pipeline "/git-commit passed all checks")"
    echo "$result" | grep -q '/git-commit'
}

@test "POSITIVE: URL line is suppressed (pre-existing filter)" {
    result="$(run_pipeline "See https://example.com/plan-implement for details")"
    ! echo "$result" | grep -q '/plan-implement'
}

@test "POSITIVE: multiple invocations of same skill are aggregated" {
    result="$(run_pipeline \
        "Invoked /code-review on the diff" \
        "Ran /code-review again after fixes" \
        "Final /code-review pass")"
    count="$(echo "$result" | grep '/code-review' | awk '{print $1}')"
    [[ "$count" -eq 3 ]]
}

@test "POSITIVE: distinct skills are each counted once" {
    result="$(run_pipeline \
        "Used /plan-implement for phase 1" \
        "Used /git-commit to land it")"
    echo "$result" | grep -q '/plan-implement'
    echo "$result" | grep -q '/git-commit'
}
