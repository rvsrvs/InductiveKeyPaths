#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for session-context-growth.sh — existing CLI interface and future signal functions.
# Signal function tests (_session_duration, _tool_name_counts, _blast_radius,
# _repeated_calls, _subagent_summary) are stubs; they will be expanded in
# plan 2026-08-08-session-stats phases 3–6 as each function is added.

bats_require_minimum_version 1.5.0

SCRIPT="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)/session-context-growth.sh"
FIXTURES="$(cd "$(dirname "$BATS_TEST_FILENAME")/fixtures" && pwd)"

# --- CLI interface ---

@test "script exists and is executable" {
	[ -f "$SCRIPT" ]
	[ -x "$SCRIPT" ]
}

@test "shebang is brew bash-5" {
	head -1 "$SCRIPT" | grep -qF "#!/opt/homebrew/bin/bash"
}

@test "header has 'when:' discoverability field" {
	grep -q "^# when:" "$SCRIPT"
}

@test "exits non-zero with clear message when --transcript points at nonexistent file" {
	run /opt/homebrew/bin/bash "$SCRIPT" --transcript /nonexistent/path.jsonl
	[ "$status" -ne 0 ]
	[[ "$output" == *"ERROR"* ]]
}

@test "exits non-zero with clear message when required tool (jq) is absent from PATH" {
	run env PATH="/dev/null" /opt/homebrew/bin/bash "$SCRIPT"
	[ "$status" -ne 0 ]
}

@test "--threshold overrides default and appears in the session header" {
	[ -f "$FIXTURES/session-duration-two-ts.jsonl" ] || skip "fixture missing"
	run /opt/homebrew/bin/bash "$SCRIPT" --transcript "$FIXTURES/session-duration-two-ts.jsonl" --threshold 50000
	[ "$status" -eq 0 ]
	[[ "$output" == *"Threshold     : 50k tokens"* ]]
}

@test "--list --project unknown slug exits non-zero with slug in the error" {
	run /opt/homebrew/bin/bash "$SCRIPT" --list --project "__no-such-project-slug-wave2__"
	[ "$status" -ne 0 ]
	[[ "$output" == *"ERROR: no project directory found for slug '__no-such-project-slug-wave2__'"* ]]
}

# --- Stub tests for signal functions added by plan 2026-08-08-session-stats ---
# Each stub is marked @skip until the corresponding plan phase lands.
# Remove skip + implement after the named phase commits.

@test "phase 0 -- --list flag emits one line per session file" {
	skip "integration-only: requires a real Claude project directory with JSONL session files on disk"
}

@test "phase 0 -- --session-id resolves a valid UUID to a transcript path" {
	skip "integration-only: requires a real Claude project directory with JSONL session files on disk"
}

@test "phase 0 -- --most-recent selects second-newest session when two exist" {
	skip "integration-only: requires a real Claude project directory with JSONL session files on disk"
}

@test "phase 3 -- _session_duration emits HH:MM:SS span when two timestamps present" {
	[ -f "$FIXTURES/session-duration-two-ts.jsonl" ] || skip "fixture missing"
	run /opt/homebrew/bin/bash "$SCRIPT" --transcript "$FIXTURES/session-duration-two-ts.jsonl"
	[ "$status" -eq 0 ]
	[[ "$output" == *"Duration      : 00:30:00"* ]]
	[[ "$output" == *"2026-08-08T10:00:00Z → 2026-08-08T10:30:00Z"* ]]
}

@test "phase 3 -- _session_duration emits '(unavailable)' when fewer than two timestamps" {
	[ -f "$FIXTURES/session-duration-no-ts.jsonl" ] || skip "fixture missing"
	run /opt/homebrew/bin/bash "$SCRIPT" --transcript "$FIXTURES/session-duration-no-ts.jsonl"
	[ "$status" -eq 0 ]
	[[ "$output" == *"Duration: (unavailable)"* ]]
}

@test "phase 4 -- _tool_name_counts output contains 'TOOL CALL COUNTS' header" {
	run /opt/homebrew/bin/bash "$SCRIPT" --transcript "$FIXTURES/session-tool-counts.jsonl"
	[ "$status" -eq 0 ]
	[[ "$output" == *"TOOL CALL COUNTS"* ]]
}

@test "phase 4 -- _tool_name_counts table lists Bash as top tool" {
	run /opt/homebrew/bin/bash "$SCRIPT" --transcript "$FIXTURES/session-tool-counts.jsonl"
	[ "$status" -eq 0 ]
	[[ "$output" == *"Bash"* ]]
	[[ "$output" == *"Total: 4 tool calls"* ]]
}

@test "phase 4 -- _tool_name_counts emits '(none)' when no tool calls present" {
	run /opt/homebrew/bin/bash "$SCRIPT" --transcript "$FIXTURES/session-duration-two-ts.jsonl"
	[ "$status" -eq 0 ]
	[[ "$output" == *"(none)"* ]]
}

@test "phase 5 -- _blast_radius output contains 'FILE BLAST RADIUS'" {
	run /opt/homebrew/bin/bash "$SCRIPT" --transcript "$FIXTURES/session-blast-radius.jsonl"
	[ "$status" -eq 0 ]
	[[ "$output" == *"FILE BLAST RADIUS"* ]]
	[[ "$output" == *"Distinct files touched: 3"* ]]
	[[ "$output" == *"Hot files"* ]]
}

@test "phase 5 -- _repeated_calls output contains 'REPEATED IDENTICAL CALLS'" {
	run /opt/homebrew/bin/bash "$SCRIPT" --transcript "$FIXTURES/session-blast-radius.jsonl"
	[ "$status" -eq 0 ]
	[[ "$output" == *"REPEATED IDENTICAL CALLS"* ]]
	[[ "$output" == *"Read"* ]]
	[[ "$output" == *"/repo/foo.swift"* ]]
}

@test "phase 5 -- _blast_radius emits '(none)' when no Read/Write/Edit calls present" {
	run /opt/homebrew/bin/bash "$SCRIPT" --transcript "$FIXTURES/session-duration-two-ts.jsonl"
	[ "$status" -eq 0 ]
	[[ "$output" == *"FILE BLAST RADIUS"* ]]
	[[ "$output" == *"(none"* ]]
}

@test "phase 5 -- _repeated_calls emits '(none)' when no calls repeated 3+ times" {
	run /opt/homebrew/bin/bash "$SCRIPT" --transcript "$FIXTURES/session-tool-counts.jsonl"
	[ "$status" -eq 0 ]
	[[ "$output" == *"REPEATED IDENTICAL CALLS"* ]]
	[[ "$output" == *"(none"* ]]
}

@test "phase 6 -- _subagent_summary output contains 'SUBAGENT SUMMARY' header" {
	run /opt/homebrew/bin/bash "$SCRIPT" --transcript "$FIXTURES/session-sidechain-summary.jsonl" --sidechains
	[ "$status" -eq 0 ]
	[[ "$output" == *"SUBAGENT SUMMARY"* ]]
	# Pin block count — fixture produces exactly 2 sidechain blocks
	[[ "$output" == *"Found 2 sidechain block(s) in transcript."* ]]
}

@test "phase 6 -- _subagent_summary emits block table and VERDICT line with --sidechains" {
	run /opt/homebrew/bin/bash "$SCRIPT" --transcript "$FIXTURES/session-sidechain-summary.jsonl" --sidechains
	[ "$status" -eq 0 ]
	# Pin token totals from fixture (sidechain blocks: 2150 + 900 = 3050 total)
	[[ "$output" == *"| TOTAL |     3050 |"* ]]
	# Pin ratio value computed from fixture (3050 sidechain / 4400 main-chain = 0.69)
	[[ "$output" == *"Ratio              : 0.69"* ]]
	# Pin verdict string
	[[ "$output" == *"VERDICT            : OK"* ]]
}

@test "phase 6 -- _subagent_summary correct ratio and verdict for known fixture" {
	run /opt/homebrew/bin/bash "$SCRIPT" --transcript "$FIXTURES/session-sidechain-summary.jsonl" --sidechains
	[ "$status" -eq 0 ]
	[[ "$output" == *"Ratio              : 0.69"* ]]
	[[ "$output" == *"VERDICT            : OK"* ]]
}

@test "phase 6 -- _subagent_summary emits graceful skip when neither --sidechains nor --since-minutes given" {
	run /opt/homebrew/bin/bash "$SCRIPT" --transcript "$FIXTURES/session-sidechain-summary.jsonl"
	[ "$status" -eq 0 ]
	[[ "$output" == *"subagent summary requires --sidechains and/or --since-minutes"* ]]
}

# Bug 7db77c1: _analyse_transcript dispatcher missing trailing echo after _repeated_calls.
# Without the fix (echo "" before the closing `}` of _analyse_transcript), the last line
# of the MAIN CHAIN section runs directly into the "=== SIDECHAINS ===" header, producing
# output like "...REPEATED IDENTICAL CALLS section=== SIDECHAINS ===" with no blank line
# separator. The fix adds `echo ""` before the closing `}` so every _analyse_transcript
# invocation ends with a blank line.
@test "bug-7db77c1 -- _analyse_transcript emits trailing blank line before next sidechain header" {
	# Without the fix (echo "" before the closing } of _analyse_transcript), the last
	# line of one sidechain's _repeated_calls section runs directly into the
	# "=== SUBAGENT N (sidechain) ===" header of the next sidechain with no blank line.
	# The fix adds echo "" at the end of _analyse_transcript so each section ends with
	# a blank line before the next header begins.
	run /opt/homebrew/bin/bash "$SCRIPT" --transcript "$FIXTURES/session-sidechain-summary.jsonl" --sidechains
	[ "$status" -eq 0 ]
	# The fixture produces 2 sidechain blocks; SUBAGENT 1's _analyse_transcript output
	# must be followed by a blank line before "=== SUBAGENT 2 (sidechain) ===" begins.
	# Walk through the output; when we hit the second SUBAGENT header the preceding
	# line must be empty (the trailing echo "" from _analyse_transcript).
	found_blank_before_header=false
	prev_line="SENTINEL"
	while IFS= read -r line; do
		if [[ "$line" == *"=== SUBAGENT 2 (sidechain) ==="* && -z "$prev_line" ]]; then
			found_blank_before_header=true
			break
		fi
		prev_line="$line"
	done <<<"$output"
	[ "$found_blank_before_header" = "true" ]
}
