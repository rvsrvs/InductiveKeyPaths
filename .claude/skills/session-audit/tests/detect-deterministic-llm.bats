#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for session-audit/scripts/detect-deterministic-llm.sh
#
# Covers all three detection patterns:
#   DETERMINISTIC_PROMPT  — deterministic-task language with no judgment keywords
#   IDENTICAL_SCHEMA      — a KEY= prefix repeats across multiple commit bodies
#   THRESHOLD_COMPARISON  — number-vs-threshold verdict with no judgment keywords
#
# Each test runs in an isolated temporary git repo (FIXTURE_ROOT) with
# refs/remotes/origin/master pinned at the initial commit; any commit added
# via add_commit() appears in origin/master..HEAD and is scanned by the script.
load 'lib/test-utils.bash'
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() { setup_fixture; }
teardown() { teardown_fixture; }

# ---------------------------------------------------------------------------
# Baseline
# ---------------------------------------------------------------------------

@test "baseline: empty commit range emits COULD_BE_SCRIPTED=none" {
    # origin/master == HEAD after setup_fixture — no commits in range.
    run "$BREW_BASH" "$DETECT_SCRIPT"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^COULD_BE_SCRIPTED=none$'
}

@test "baseline: judgment-only commits emit COULD_BE_SCRIPTED=none" {
    add_commit "weigh the trade-offs between two approaches"
    add_commit "assess whether the design meets quality criteria"
    add_commit "evaluate options before deciding on the architecture"
    run "$BREW_BASH" "$DETECT_SCRIPT"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^COULD_BE_SCRIPTED=none$'
}

# ---------------------------------------------------------------------------
# Pattern 1 — DETERMINISTIC_PROMPT
# ---------------------------------------------------------------------------

@test "P1: fires on 'check if' subject with no judgment keyword" {
    add_commit "check if the build passes"
    run "$BREW_BASH" "$DETECT_SCRIPT"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q 'COULD_BE_SCRIPTED_PATTERN=DETERMINISTIC_PROMPT'
    ! printf '%s\n' "$output" | grep -q '^COULD_BE_SCRIPTED=none$'
}

@test "P1: fires on 'list all' subject with no judgment keyword" {
    add_commit "list all open bugs for the release"
    run "$BREW_BASH" "$DETECT_SCRIPT"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q 'COULD_BE_SCRIPTED_PATTERN=DETERMINISTIC_PROMPT'
}

@test "P1: fires on 'verify that' subject with no judgment keyword" {
    add_commit "verify that the index contains all plan rows"
    run "$BREW_BASH" "$DETECT_SCRIPT"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q 'COULD_BE_SCRIPTED_PATTERN=DETERMINISTIC_PROMPT'
}

@test "P1: fires on deterministic language in commit body, not just subject" {
    # Neutral subject, deterministic body line.
    add_commit "add feature" "count the number of open issues in the bug tracker"
    run "$BREW_BASH" "$DETECT_SCRIPT"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q 'COULD_BE_SCRIPTED_PATTERN=DETERMINISTIC_PROMPT'
}

@test "P1: fires case-insensitively ('Count The' matches)" {
    add_commit "Count The open items in the backlog"
    run "$BREW_BASH" "$DETECT_SCRIPT"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q 'COULD_BE_SCRIPTED_PATTERN=DETERMINISTIC_PROMPT'
}

@test "P1: suppressed when judgment keyword co-occurs on same line" {
    # 'check if' + 'assess' on the same line → judgment wins.
    add_commit "check if we should assess the migration risk"
    run "$BREW_BASH" "$DETECT_SCRIPT"
    [ "$status" -eq 0 ]
    ! printf '%s\n' "$output" | grep -q 'COULD_BE_SCRIPTED_PATTERN=DETERMINISTIC_PROMPT'
}

@test "P1: suppressed when 'evaluate' co-occurs with 'find all'" {
    add_commit "evaluate which approach to use — find all affected files first"
    run "$BREW_BASH" "$DETECT_SCRIPT"
    [ "$status" -eq 0 ]
    ! printf '%s\n' "$output" | grep -q 'COULD_BE_SCRIPTED_PATTERN=DETERMINISTIC_PROMPT'
}

# ---------------------------------------------------------------------------
# Pattern 2 — IDENTICAL_SCHEMA
# ---------------------------------------------------------------------------

@test "P2: fires when the same KEY= prefix appears in two commit bodies" {
    add_commit "first agent run" "RESULT=pass"
    add_commit "second agent run" "RESULT=pass"
    run "$BREW_BASH" "$DETECT_SCRIPT"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q 'COULD_BE_SCRIPTED_PATTERN=IDENTICAL_SCHEMA'
    ! printf '%s\n' "$output" | grep -q '^COULD_BE_SCRIPTED=none$'
}

@test "P2: fires for any all-caps key with underscore (e.g. SIGNAL_VALUE)" {
    add_commit "step one" "SIGNAL_VALUE=42"
    add_commit "step two" "SIGNAL_VALUE=99"
    run "$BREW_BASH" "$DETECT_SCRIPT"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q 'COULD_BE_SCRIPTED_PATTERN=IDENTICAL_SCHEMA'
}

@test "P2: silent when a KEY= prefix appears in only one commit body" {
    add_commit "one-off output" "RESULT=pass"
    run "$BREW_BASH" "$DETECT_SCRIPT"
    [ "$status" -eq 0 ]
    ! printf '%s\n' "$output" | grep -q 'COULD_BE_SCRIPTED_PATTERN=IDENTICAL_SCHEMA'
}

@test "P2: silent when key= is lowercase (pattern requires uppercase)" {
    add_commit "first run" "result=pass"
    add_commit "second run" "result=pass"
    run "$BREW_BASH" "$DETECT_SCRIPT"
    [ "$status" -eq 0 ]
    ! printf '%s\n' "$output" | grep -q 'COULD_BE_SCRIPTED_PATTERN=IDENTICAL_SCHEMA'
}

# ---------------------------------------------------------------------------
# Pattern 3 — THRESHOLD_COMPARISON
# ---------------------------------------------------------------------------

@test "P3: fires on 'greater than' with no judgment keyword" {
    add_commit "result is greater than 5"
    run "$BREW_BASH" "$DETECT_SCRIPT"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q 'COULD_BE_SCRIPTED_PATTERN=THRESHOLD_COMPARISON'
    ! printf '%s\n' "$output" | grep -q '^COULD_BE_SCRIPTED=none$'
}

@test "P3: fires on 'less than' with no judgment keyword" {
    add_commit "count is less than the required minimum"
    run "$BREW_BASH" "$DETECT_SCRIPT"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q 'COULD_BE_SCRIPTED_PATTERN=THRESHOLD_COMPARISON'
}

@test "P3: fires on 'threshold' word with no judgment keyword" {
    add_commit "check whether the error rate exceeds the threshold"
    run "$BREW_BASH" "$DETECT_SCRIPT"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q 'COULD_BE_SCRIPTED_PATTERN=THRESHOLD_COMPARISON'
}

@test "P3: fires on 'exceed N' pattern with no judgment keyword" {
    add_commit "stop when latency values exceed 200"
    run "$BREW_BASH" "$DETECT_SCRIPT"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q 'COULD_BE_SCRIPTED_PATTERN=THRESHOLD_COMPARISON'
}

@test "P3: suppressed when 'evaluate' co-occurs with 'threshold'" {
    add_commit "evaluate whether the threshold of 5 is appropriate"
    run "$BREW_BASH" "$DETECT_SCRIPT"
    [ "$status" -eq 0 ]
    ! printf '%s\n' "$output" | grep -q 'COULD_BE_SCRIPTED_PATTERN=THRESHOLD_COMPARISON'
}

@test "P3: suppressed when 'decide whether' co-occurs with 'greater than'" {
    add_commit "decide whether a value greater than 3 should trigger an alert"
    run "$BREW_BASH" "$DETECT_SCRIPT"
    [ "$status" -eq 0 ]
    ! printf '%s\n' "$output" | grep -q 'COULD_BE_SCRIPTED_PATTERN=THRESHOLD_COMPARISON'
}

# ---------------------------------------------------------------------------
# Cross-pattern and count assertions
# ---------------------------------------------------------------------------

@test "multiple patterns in one session accumulate COULD_BE_SCRIPTED count >= 2" {
    add_commit "check if the file exists"
    add_commit "count is greater than the allowed threshold"
    run "$BREW_BASH" "$DETECT_SCRIPT"
    [ "$status" -eq 0 ]
    ! printf '%s\n' "$output" | grep -q '^COULD_BE_SCRIPTED=none$'
    count=$(printf '%s\n' "$output" | sed -n 's/^COULD_BE_SCRIPTED=//p' | tail -1)
    [ "$count" -ge 2 ]
}

# ---------------------------------------------------------------------------
# Fork-point isolation
# ---------------------------------------------------------------------------

@test "commits before origin/master fork point are not scanned" {
    # Add a 'bad' commit (would match DETERMINISTIC_PROMPT), then advance origin/master
    # past it so it falls below the fork point. Add a clean commit as new work.
    add_commit "check if the old result is correct"
    advance_origin_master
    add_commit "chore: improve test coverage prose"
    run "$BREW_BASH" "$DETECT_SCRIPT"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^COULD_BE_SCRIPTED=none$'
}
