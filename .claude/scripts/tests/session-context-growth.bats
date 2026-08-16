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

@test "shebang is env bash plus the bash-5 guard preamble" {
	head -1 "$SCRIPT" | grep -qF "#!/usr/bin/env bash"
	grep -qF 'if ((BASH_VERSINFO[0] < 5)); then' "$SCRIPT"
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

# Hermetic Claude project dir under a fake HOME so --list / --session-id /
# --most-recent do not depend on a live ~/.claude tree.
_scg_slug() {
	local p="$1"
	p="${p//\//-}"
	p="${p//./-}"
	printf '%s' "$p"
}

_scg_fake_home() {
	local home="$1"
	mkdir -p "$home/.claude/projects" \
		"$home/Library/Developer/Xcode/CodingAssistant/ClaudeAgentConfig/projects"
}

@test "phase 0 -- --list flag emits one line per session file" {
	[ -f "$FIXTURES/session-duration-two-ts.jsonl" ] || skip "fixture missing"
	local home proj
	home="$(mktemp -d)"
	_scg_fake_home "$home"
	proj="$home/.claude/projects/wave2-list-proj"
	mkdir -p "$proj"
	cp "$FIXTURES/session-duration-two-ts.jsonl" "$proj/aaaaaaaa-1111-2222-3333-444444444444.jsonl"
	cp "$FIXTURES/session-duration-no-ts.jsonl" "$proj/bbbbbbbb-1111-2222-3333-444444444444.jsonl"
	printf '%s\n' '{"type":"ai-title","aiTitle":"list-fixture"}' \
		>>"$proj/aaaaaaaa-1111-2222-3333-444444444444.jsonl"
	HOME="$home" run /opt/homebrew/bin/bash "$SCRIPT" --list --project wave2-list-proj
	rm -rf "$home"
	[ "$status" -eq 0 ]
	[[ "$output" == *"Sessions in:"* ]]
	[[ "$output" == *"aaaaaaaa"* ]]
	[[ "$output" == *"bbbbbbbb"* ]]
	[[ "$output" == *"list-fixture"* ]]
}

@test "phase 0 -- --session-id resolves a valid UUID to a transcript path" {
	[ -f "$FIXTURES/session-duration-two-ts.jsonl" ] || skip "fixture missing"
	local home uuid
	home="$(mktemp -d)"
	_scg_fake_home "$home"
	uuid="cccccccc-1111-2222-3333-444444444444"
	mkdir -p "$home/.claude/projects/wave2-sid"
	cp "$FIXTURES/session-duration-two-ts.jsonl" "$home/.claude/projects/wave2-sid/${uuid}.jsonl"
	HOME="$home" run /opt/homebrew/bin/bash "$SCRIPT" --session-id "$uuid"
	rm -rf "$home"
	[ "$status" -eq 0 ]
	[[ "$output" == *"Duration      : 00:30:00"* ]]
}

@test "phase 0 -- --most-recent selects second-newest session when two exist" {
	[ -f "$FIXTURES/session-duration-two-ts.jsonl" ] || skip "fixture missing"
	[ -f "$FIXTURES/session-duration-no-ts.jsonl" ] || skip "fixture missing"
	local home slug proj
	home="$(mktemp -d)"
	_scg_fake_home "$home"
	slug="$(_scg_slug "$(git rev-parse --show-toplevel)")"
	proj="$home/.claude/projects/$slug"
	mkdir -p "$proj"
	cp "$FIXTURES/session-duration-no-ts.jsonl" "$proj/older-1111-2222-3333-444444444444.jsonl"
	cp "$FIXTURES/session-duration-two-ts.jsonl" "$proj/newer-1111-2222-3333-444444444444.jsonl"
	touch -t 202601010101 "$proj/older-1111-2222-3333-444444444444.jsonl"
	touch -t 202601020202 "$proj/newer-1111-2222-3333-444444444444.jsonl"
	HOME="$home" run /opt/homebrew/bin/bash "$SCRIPT" --most-recent
	rm -rf "$home"
	[ "$status" -eq 0 ]
	# Older file has no timestamps → duration unavailable. Newer (current) is skipped.
	[[ "$output" == *"Duration: (unavailable)"* ]]
}

@test "--since-minutes analyses sibling jsonl files in the transcript directory" {
	[ -f "$FIXTURES/session-duration-two-ts.jsonl" ] || skip "fixture missing"
	local dir
	dir="$(mktemp -d)"
	cp "$FIXTURES/session-duration-two-ts.jsonl" "$dir/main.jsonl"
	cp "$FIXTURES/session-duration-two-ts.jsonl" "$dir/sibling.jsonl"
	run /opt/homebrew/bin/bash "$SCRIPT" --transcript "$dir/main.jsonl" --since-minutes 99999
	rm -rf "$dir"
	[ "$status" -eq 0 ]
	[[ "$output" == *"WORKFLOW SESSION FILES"* ]]
	[[ "$output" == *"Found 1 workflow-session file(s)"* ]]
	[[ "$output" == *"sibling.jsonl"* ]]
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

# --- Scriptability scoring (_score / _verdict / large-call table) ---

_scg_source_access_lib() {
	# shellcheck disable=SC1091
	source "$(cd "$(dirname "$SCRIPT")" && pwd)/lib/session-context-growth-access-lib.sh"
}

_scg_write_tool_jsonl() {
	local dest="$1" name="$2" body="$3"
	local extra_json="${4:-}"
	local user='{"type":"user","timestamp":"2026-08-08T10:00:00.000Z","message":{"role":"user","content":[{"type":"text","text":"hi"}]},"promptSource":"sdk"}'
	local input
	if [[ "$name" == "Write" ]]; then
		input="$(jq -nc --arg c "$body" --arg p "${extra_json:-/tmp/out.sh}" \
			'{file_path:$p, content:$c}')"
	else
		input="$(jq -nc --arg c "$body" '{command:$c}')"
	fi
	{
		printf '%s\n' "$user"
		jq -nc --arg n "$name" --argjson inp "$input" \
			'{type:"assistant",timestamp:"2026-08-08T10:01:00.000Z",message:{role:"assistant",usage:{input_tokens:100,cache_creation_input_tokens:0,cache_read_input_tokens:0,output_tokens:50},content:[{type:"tool_use",id:"t1",name:$n,input:$inp}]}}'
	} >"$dest"
}

@test "_score: large shebang+flow bash is SCRIPT (>=8)" {
	_scg_source_access_lib
	# 10000→+3, 30 lines→+3, flow→+2, shebang→+1 = 9
	run _score 10000 30 true true false
	[ "$status" -eq 0 ]
	[ "$output" = "9" ]
	run _verdict 9 Bash false
	[[ "$output" == SCRIPT* ]]
	[[ "$output" == *"/script-extract recommended"* ]]
}

@test "_score: mid-size flow call is REVIEW (5-7)" {
	_scg_source_access_lib
	# 5000→+2, 15 lines→+2, flow→+2 = 6
	run _score 5000 15 true false false
	[ "$output" = "6" ]
	run _verdict 6 Bash false
	[[ "$output" == REVIEW* ]]
}

@test "_score: small large-bucket call is SKIP (<5)" {
	_scg_source_access_lib
	# 2000→+1, 3 lines→+1 = 2
	run _score 2000 3 false false false
	[ "$output" = "2" ]
	run _verdict 2 Bash false
	[[ "$output" == SKIP* ]]
}

@test "_verdict: Write to .sh is SCRIPT regardless of numeric score" {
	_scg_source_access_lib
	run _verdict 2 Write true
	[[ "$output" == SCRIPT* ]]
	[[ "$output" == *"writing a .sh"* ]]
}

@test "SCRIPTABILITY SCORING table includes a 2000+ char Bash SCRIPT verdict" {
	local dir body i
	dir="$(mktemp -d)"
	body=$'#!/bin/bash\n'
	for i in $(seq 1 40); do
		body+="if true; then echo pad-${i}"$'\n'
	done
	while [[ ${#body} -lt 10000 ]]; do
		body+="x"
	done
	_scg_write_tool_jsonl "$dir/t.jsonl" Bash "$body"
	run /opt/homebrew/bin/bash "$SCRIPT" --transcript "$dir/t.jsonl"
	rm -rf "$dir"
	[ "$status" -eq 0 ]
	[[ "$output" == *"SCRIPTABILITY SCORING"* ]]
	[[ "$output" == *"→ SCRIPT"* ]]
}

@test "SCRIPTABILITY SCORING table marks Write to .sh as already-a-script" {
	local dir body
	dir="$(mktemp -d)"
	body="$(printf 'x%.0s' {1..2100})"
	_scg_write_tool_jsonl "$dir/t.jsonl" Write "$body" "scripts/extracted.sh"
	run /opt/homebrew/bin/bash "$SCRIPT" --transcript "$dir/t.jsonl"
	rm -rf "$dir"
	[ "$status" -eq 0 ]
	[[ "$output" == *"SCRIPTABILITY SCORING"* ]]
	[[ "$output" == *"writing a .sh"* ]]
}
