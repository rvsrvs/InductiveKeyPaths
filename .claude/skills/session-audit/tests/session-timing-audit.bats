#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for session-audit/scripts/session-timing-audit.sh
#
# Covers:
#   error — missing --transcript arg
#   error — transcript file not found
#   empty — transcript has no Bash tool_use entries
#   basic — one .claude/ script invocation, elapsed reported correctly
#   slow  — script exceeding its threshold is flagged in SLOW_SCRIPTS section
#   multi — multiple invocations sorted descending by elapsed

load 'lib/test-utils.bash'
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    TIMING_SCRIPT="$(git -C "${BATS_TEST_DIRNAME}" rev-parse --show-toplevel)/.claude/skills/session-audit/scripts/session-timing-audit.sh"
    WORK="$(mktemp -d)"
}

teardown() { rm -rf "$WORK"; }

# ---------------------------------------------------------------------------
# Helper — write a minimal JSONL transcript fixture
#
# make_transcript <file> <use_ts> <result_ts> <command>
#   Writes two JSONL lines: one assistant (tool_use) and one user (tool_result).
# ---------------------------------------------------------------------------
make_transcript() {
    local file="$1" use_ts="$2" result_ts="$3" cmd="$4"
    local id="toolu_test_$(date +%s)"
    printf '{"type":"assistant","timestamp":"%s","message":{"role":"assistant","content":[{"type":"tool_use","id":"%s","name":"Bash","input":{"command":"%s"}}]}}\n' \
        "$use_ts" "$id" "$cmd" > "$file"
    printf '{"type":"user","timestamp":"%s","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"%s","content":"ok"}]}}\n' \
        "$result_ts" "$id" >> "$file"
}

# ---------------------------------------------------------------------------
# Error handling
# ---------------------------------------------------------------------------

# Not an error: "no transcript" is an answer this script owns, so the caller does not have to
# substitute one (A5 — the session-audit workflow used to do exactly that in JavaScript).
@test "no --transcript: reports unavailability and exits 0" {
    run "$BREW_BASH" "$TIMING_SCRIPT"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q 'SCRIPT_INVOCATIONS=0'
    printf '%s\n' "$output" | grep -q 'timing not available'
    printf '%s\n' "$output" | grep -q 'SLOW_SCRIPTS=none'
}

@test "error: an unknown argument still exits 1" {
    run "$BREW_BASH" "$TIMING_SCRIPT" --nope
    [ "$status" -eq 1 ]
    printf '%s\n' "$output" "$stderr" | grep -qiE 'unknown|usage'
}

@test "error: non-existent transcript exits 1" {
    run "$BREW_BASH" "$TIMING_SCRIPT" --transcript "/no/such/file.jsonl"
    [ "$status" -eq 1 ]
    printf '%s\n' "$output" "$stderr" | grep -qiE 'not found|error'
}

# ---------------------------------------------------------------------------
# Empty / no-match cases
# ---------------------------------------------------------------------------

@test "empty: transcript with no Bash tool_use emits SCRIPT_INVOCATIONS=0" {
    printf '{"type":"user","timestamp":"2026-08-07T10:00:00.000Z","message":{"role":"user","content":[{"type":"text","text":"hello"}]}}\n' > "$WORK/t.jsonl"
    run "$BREW_BASH" "$TIMING_SCRIPT" --transcript "$WORK/t.jsonl"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^SCRIPT_INVOCATIONS=0$'
}

@test "empty: Bash tool_use with non-.claude command emits SCRIPT_INVOCATIONS=0" {
    make_transcript "$WORK/t.jsonl" \
        "2026-08-07T10:00:00.000Z" \
        "2026-08-07T10:00:05.000Z" \
        "git status"
    run "$BREW_BASH" "$TIMING_SCRIPT" --transcript "$WORK/t.jsonl"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^SCRIPT_INVOCATIONS=0$'
}

# ---------------------------------------------------------------------------
# Basic timing
# ---------------------------------------------------------------------------

@test "basic: .claude/scripts invocation reports correct elapsed and SCRIPT_INVOCATIONS=1" {
    make_transcript "$WORK/t.jsonl" \
        "2026-08-07T10:00:00.000Z" \
        "2026-08-07T10:00:25.000Z" \
        "bash .claude/scripts/pr-preflight.sh"
    run "$BREW_BASH" "$TIMING_SCRIPT" --transcript "$WORK/t.jsonl"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^SCRIPT_INVOCATIONS=1$'
    printf '%s\n' "$output" | grep -q 'pr-preflight.sh'
    printf '%s\n' "$output" | grep -q '25s'
}

@test "basic: .claude/skills skill-local script is also matched" {
    make_transcript "$WORK/t.jsonl" \
        "2026-08-07T10:00:00.000Z" \
        "2026-08-07T10:00:08.000Z" \
        "bash .claude/skills/gh-pr-create/scripts/pr-preflight.sh"
    run "$BREW_BASH" "$TIMING_SCRIPT" --transcript "$WORK/t.jsonl"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^SCRIPT_INVOCATIONS=1$'
    printf '%s\n' "$output" | grep -q 'pr-preflight.sh'
}

# ---------------------------------------------------------------------------
# Slow-script flagging
# ---------------------------------------------------------------------------

@test "slow: script over 15s threshold appears in SLOW_SCRIPTS section" {
    make_transcript "$WORK/t.jsonl" \
        "2026-08-07T10:00:00.000Z" \
        "2026-08-07T10:00:40.000Z" \
        "bash .claude/scripts/plan-bug-enumerate.sh --kind bug"
    run "$BREW_BASH" "$TIMING_SCRIPT" --transcript "$WORK/t.jsonl"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q 'SLOW_SCRIPTS'
    printf '%s\n' "$output" | grep -q 'plan-bug-enumerate.sh'
}

@test "slow: script within threshold does not appear in SLOW_SCRIPTS" {
    make_transcript "$WORK/t.jsonl" \
        "2026-08-07T10:00:00.000Z" \
        "2026-08-07T10:00:05.000Z" \
        "bash .claude/scripts/enforce-worktree-branch.sh --preflight"
    run "$BREW_BASH" "$TIMING_SCRIPT" --transcript "$WORK/t.jsonl"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q 'SLOW_SCRIPTS=none'
}

# ---------------------------------------------------------------------------
# Multiple invocations — sort order
# ---------------------------------------------------------------------------

@test "multi: multiple invocations are sorted by elapsed descending" {
    local id1="toolu_a111" id2="toolu_b222"
    # Script A: 30 seconds. Script B: 5 seconds.
    printf '{"type":"assistant","timestamp":"2026-08-07T10:00:00.000Z","message":{"role":"assistant","content":[{"type":"tool_use","id":"%s","name":"Bash","input":{"command":"bash .claude/scripts/cli-preflight.sh"}}]}}\n' "$id1" > "$WORK/t.jsonl"
    printf '{"type":"user","timestamp":"2026-08-07T10:00:30.000Z","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"%s","content":"ok"}]}}\n' "$id1" >> "$WORK/t.jsonl"
    printf '{"type":"assistant","timestamp":"2026-08-07T10:01:00.000Z","message":{"role":"assistant","content":[{"type":"tool_use","id":"%s","name":"Bash","input":{"command":"bash .claude/scripts/enforce-worktree-branch.sh --preflight"}}]}}\n' "$id2" >> "$WORK/t.jsonl"
    printf '{"type":"user","timestamp":"2026-08-07T10:01:05.000Z","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"%s","content":"ok"}]}}\n' "$id2" >> "$WORK/t.jsonl"

    run "$BREW_BASH" "$TIMING_SCRIPT" --transcript "$WORK/t.jsonl"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^SCRIPT_INVOCATIONS=2$'
    # cli-preflight.sh (30s) must appear before enforce-worktree-branch.sh (5s)
    cli_line=$(printf '%s\n' "$output" | grep -n 'cli-preflight.sh' | cut -d: -f1)
    enforce_line=$(printf '%s\n' "$output" | grep -n 'enforce-worktree-branch.sh' | cut -d: -f1)
    [ "$cli_line" -lt "$enforce_line" ]
}
