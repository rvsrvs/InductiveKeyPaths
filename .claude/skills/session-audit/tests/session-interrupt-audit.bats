#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Basename-matched READY suite for session-interrupt-audit.sh.
# Does not replace test-session-interrupt-audit.bats.

load 'lib/test-utils.bash'
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
	INTERRUPT_SCRIPT="$(git -C "${BATS_TEST_DIRNAME}" rev-parse --show-toplevel)/.claude/skills/session-audit/scripts/session-interrupt-audit.sh"
	WORK="$(mktemp -d)"
}

teardown() { rm -rf "$WORK"; }

make_pair() {
	local file="$1" id="$2" name="$3" cmd="$4"
	local use_ts="$5" result_ts="$6" perm_mode="$7"
	local perm_field
	if [[ -n "$perm_mode" ]]; then
		perm_field="\"$perm_mode\""
	else
		perm_field="null"
	fi
	printf '{"type":"assistant","timestamp":"%s","message":{"role":"assistant","content":[{"type":"tool_use","id":"%s","name":"%s","input":{"command":"%s"}}]}}\n' \
		"$use_ts" "$id" "$name" "$cmd" >>"$file"
	printf '{"type":"user","timestamp":"%s","permissionMode":%s,"message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"%s","content":"ok"}]}}\n' \
		"$result_ts" "$perm_field" "$id" >>"$file"
}

@test "script exists" {
	[ -f "$INTERRUPT_SCRIPT" ]
}

@test "--help prints usage and exits 0" {
	run "$BREW_BASH" "$INTERRUPT_SCRIPT" --help
	[ "$status" -eq 0 ]
	[[ "$output" == *"Usage:"* ]]
}

@test "--transcript classifies a dontAsk pair as Allowlisted" {
	make_pair "$WORK/t.jsonl" "toolu_aa01" "Bash" "git status" \
		"2026-08-09T10:00:00.000Z" "2026-08-09T10:00:00.050Z" "dontAsk"
	run "$BREW_BASH" "$INTERRUPT_SCRIPT" --transcript "$WORK/t.jsonl"
	[ "$status" -eq 0 ]
	printf '%s\n' "$output" | grep -qi 'Allowlisted'
}

@test "--threshold-ms 1000 reclassifies a 2000ms pair as Interrupted (approved" {
	make_pair "$WORK/t2.jsonl" "toolu_ff06" "Bash" "git log --oneline" \
		"2026-08-09T10:00:10.000Z" "2026-08-09T10:00:12.000Z" ""
	run "$BREW_BASH" "$INTERRUPT_SCRIPT" --transcript "$WORK/t2.jsonl" --threshold-ms 1000
	[ "$status" -eq 0 ]
	printf '%s\n' "$output" | grep -q 'Interrupted (approved'
}

@test "--session-id unknown uuid exits 1 with not found" {
	run "$BREW_BASH" "$INTERRUPT_SCRIPT" --session-id 00000000-0000-0000-0000-000000000000
	[ "$status" -eq 1 ]
	[[ "$output" == *"not found"* ]]
}

@test "--most-recent with empty HOME project dirs exits 1" {
	HOME="$WORK/empty-home"
	mkdir -p "$HOME"
	export HOME
	run "$BREW_BASH" "$INTERRUPT_SCRIPT" --most-recent
	[ "$status" -eq 1 ]
	[[ "$output" == *"no project directory found"* || "$output" == *"no session"* ]]
}

@test "--transcript and --session-id are mutually exclusive" {
	make_pair "$WORK/t.jsonl" "toolu_aa01" "Bash" "git status" \
		"2026-08-09T10:00:00.000Z" "2026-08-09T10:00:00.050Z" "dontAsk"
	run "$BREW_BASH" "$INTERRUPT_SCRIPT" --transcript "$WORK/t.jsonl" --session-id deadbeef
	[ "$status" -eq 1 ]
	[[ "$output" == *"mutually exclusive"* ]]
}

@test "--session-id resolves a fixture jsonl under HOME and classifies it" {
	local home uuid proj
	home="$(mktemp -d)"
	uuid="dddddddd-1111-2222-3333-444444444444"
	proj="$home/.claude/projects/wave2-sia"
	mkdir -p "$proj" \
		"$home/Library/Developer/Xcode/CodingAssistant/ClaudeAgentConfig/projects"
	make_pair "$proj/${uuid}.jsonl" "toolu_aa01" "Bash" "git status" \
		"2026-08-09T10:00:00.000Z" "2026-08-09T10:00:00.050Z" "dontAsk"
	HOME="$home" run "$BREW_BASH" "$INTERRUPT_SCRIPT" --session-id "$uuid"
	rm -rf "$home"
	[ "$status" -eq 0 ]
	printf '%s\n' "$output" | grep -qi 'Allowlisted'
}

@test "--most-recent analyses the older of two HOME project sessions" {
	local home slug proj
	home="$(mktemp -d)"
	slug="$(git rev-parse --show-toplevel)"
	slug="${slug//\//-}"
	slug="${slug//./-}"
	proj="$home/.claude/projects/$slug"
	mkdir -p "$proj" \
		"$home/Library/Developer/Xcode/CodingAssistant/ClaudeAgentConfig/projects"
	make_pair "$proj/older-1111-2222-3333-444444444444.jsonl" "toolu_old" "Bash" "git status" \
		"2026-08-09T10:00:00.000Z" "2026-08-09T10:00:00.050Z" "dontAsk"
	make_pair "$proj/newer-1111-2222-3333-444444444444.jsonl" "toolu_new" "Bash" "git log" \
		"2026-08-09T10:00:10.000Z" "2026-08-09T10:00:12.000Z" ""
	touch -t 202601010101 "$proj/older-1111-2222-3333-444444444444.jsonl"
	touch -t 202601020202 "$proj/newer-1111-2222-3333-444444444444.jsonl"
	HOME="$home" run "$BREW_BASH" "$INTERRUPT_SCRIPT" --most-recent
	rm -rf "$home"
	[ "$status" -eq 0 ]
	printf '%s\n' "$output" | grep -qi 'Allowlisted'
}

@test "--transcript classifies bypassPermissions as Bypass mode" {
	make_pair "$WORK/bypass.jsonl" "toolu_bp01" "Bash" "rm -rf /tmp/x" \
		"2026-08-09T10:00:00.000Z" "2026-08-09T10:00:00.050Z" "bypassPermissions"
	run "$BREW_BASH" "$INTERRUPT_SCRIPT" --transcript "$WORK/bypass.jsonl"
	[ "$status" -eq 0 ]
	printf '%s\n' "$output" | grep -q -- 'Bypass mode'
	printf '%s\n' "$output" | grep -A1 -- 'Bypass mode' | grep -q 'Bash'
}

@test "--transcript classifies a tool_use with no result as Interrupted (denied" {
	printf '{"type":"assistant","timestamp":"2026-08-09T10:00:00.000Z","message":{"role":"assistant","content":[{"type":"tool_use","id":"toolu_dn01","name":"Bash","input":{"command":"git push"}}]}}\n' \
		>"$WORK/denied.jsonl"
	run "$BREW_BASH" "$INTERRUPT_SCRIPT" --transcript "$WORK/denied.jsonl"
	[ "$status" -eq 0 ]
	printf '%s\n' "$output" | grep -q 'Interrupted (denied'
	printf '%s\n' "$output" | grep -A1 'Interrupted (denied' | grep -q 'git push'
}

@test "--transcript classifies a fast null-mode pair as Unlisted fast" {
	make_pair "$WORK/fast.jsonl" "toolu_uf01" "Bash" "git status" \
		"2026-08-09T10:00:00.000Z" "2026-08-09T10:00:00.050Z" ""
	run "$BREW_BASH" "$INTERRUPT_SCRIPT" --transcript "$WORK/fast.jsonl"
	[ "$status" -eq 0 ]
	printf '%s\n' "$output" | grep -q 'Unlisted fast'
	printf '%s\n' "$output" | grep -A1 'Unlisted fast' | grep -q 'git status'
}

@test "--transcript classifies missing timestamps as Unknown timing" {
	printf '{"type":"assistant","message":{"role":"assistant","content":[{"type":"tool_use","id":"toolu_ut01","name":"Bash","input":{"command":"sleep 1"}}]}}\n' \
		>"$WORK/unknown.jsonl"
	printf '{"type":"user","permissionMode":null,"message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"toolu_ut01","content":"ok"}]}}\n' \
		>>"$WORK/unknown.jsonl"
	run "$BREW_BASH" "$INTERRUPT_SCRIPT" --transcript "$WORK/unknown.jsonl"
	[ "$status" -eq 0 ]
	printf '%s\n' "$output" | grep -q 'Unknown timing'
	printf '%s\n' "$output" | grep -A1 'Unknown timing' | grep -q 'sleep 1'
}
