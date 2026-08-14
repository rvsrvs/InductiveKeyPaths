#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for session-audit/scripts/session-interrupt-audit.sh
#
# Covers:
#   dontAsk      — permissionMode dontAsk → ALLOWLISTED
#   bypass       — permissionMode bypassPermissions → BYPASS
#   interrupted  — delta > 4000ms, null permissionMode → INTERRUPTED_APPROVED
#   unlisted     — delta ≤ 4000ms, null permissionMode → UNLISTED_FAST
#   denied       — unmatched tool_use_id → INTERRUPTED_DENIED (best-effort)
#   threshold    — --threshold-ms 1000 reclassifies 2000ms pair as INTERRUPTED_APPROVED

load 'lib/test-utils.bash'
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
	INTERRUPT_SCRIPT="$(git -C "${BATS_TEST_DIRNAME}" rev-parse --show-toplevel)/.claude/skills/session-audit/scripts/session-interrupt-audit.sh"
	WORK="$(mktemp -d)"
}

teardown() { rm -rf "$WORK"; }

# ---------------------------------------------------------------------------
# Helper — write a paired tool_use + tool_result JSONL entry
#
# make_pair <file> <id> <name> <cmd> <use_ts> <result_ts> <perm_mode>
#   <perm_mode> may be empty to emit null.
# ---------------------------------------------------------------------------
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

# ---------------------------------------------------------------------------
# Helper — write a tool_use with NO matching tool_result (INTERRUPTED_DENIED)
# ---------------------------------------------------------------------------
make_orphan_use() {
	local file="$1" id="$2" name="$3" cmd="$4" use_ts="$5"
	printf '{"type":"assistant","timestamp":"%s","message":{"role":"assistant","content":[{"type":"tool_use","id":"%s","name":"%s","input":{"command":"%s"}}]}}\n' \
		"$use_ts" "$id" "$name" "$cmd" >>"$file"
}

# ---------------------------------------------------------------------------
# Build a shared fixture transcript for most tests
# ---------------------------------------------------------------------------
build_fixture() {
	local file="$1"
	: >"$file"

	# 1. dontAsk → ALLOWLISTED (instantaneous, permissionMode set)
	make_pair "$file" "toolu_aa01" "Bash" "git status" \
		"2026-08-09T10:00:00.000Z" "2026-08-09T10:00:00.050Z" "dontAsk"

	# 2. bypassPermissions → BYPASS
	make_pair "$file" "toolu_bb02" "Bash" "rm -rf /tmp/x" \
		"2026-08-09T10:00:01.000Z" "2026-08-09T10:00:01.050Z" "bypassPermissions"

	# 3. delta 6000ms, null permissionMode → INTERRUPTED_APPROVED
	make_pair "$file" "toolu_cc03" "Bash" "xcodebuild test" \
		"2026-08-09T10:00:02.000Z" "2026-08-09T10:00:08.000Z" ""

	# 4. delta 2000ms, null permissionMode → UNLISTED_FAST (at default 4000ms threshold)
	make_pair "$file" "toolu_dd04" "Bash" "git diff" \
		"2026-08-09T10:00:10.000Z" "2026-08-09T10:00:12.000Z" ""

	# 5. orphan tool_use → INTERRUPTED_DENIED (best-effort)
	make_orphan_use "$file" "toolu_ee05" "Read" "/path/to/file.swift" \
		"2026-08-09T10:00:20.000Z"
}

# ---------------------------------------------------------------------------
# Classification assertions
# ---------------------------------------------------------------------------

@test "dontAsk permissionMode → ALLOWLISTED in output" {
	build_fixture "$WORK/t.jsonl"
	run "$BREW_BASH" "$INTERRUPT_SCRIPT" --transcript "$WORK/t.jsonl"
	[ "$status" -eq 0 ]
	printf '%s\n' "$output" | grep -qi 'Allowlisted'
}

@test "bypassPermissions → BYPASS in output" {
	build_fixture "$WORK/t.jsonl"
	run "$BREW_BASH" "$INTERRUPT_SCRIPT" --transcript "$WORK/t.jsonl"
	[ "$status" -eq 0 ]
	printf '%s\n' "$output" | grep -q 'Bypass mode'
}

@test "delta > 4000ms null permissionMode → INTERRUPTED_APPROVED in output" {
	build_fixture "$WORK/t.jsonl"
	run "$BREW_BASH" "$INTERRUPT_SCRIPT" --transcript "$WORK/t.jsonl"
	[ "$status" -eq 0 ]
	printf '%s\n' "$output" | grep -q 'INTERRUPTED_APPROVED\|Interrupted (approved'
}

@test "delta <= 4000ms null permissionMode → UNLISTED_FAST in output" {
	build_fixture "$WORK/t.jsonl"
	run "$BREW_BASH" "$INTERRUPT_SCRIPT" --transcript "$WORK/t.jsonl"
	[ "$status" -eq 0 ]
	printf '%s\n' "$output" | grep -q 'UNLISTED_FAST\|Unlisted fast'
}

@test "unmatched tool_use_id → INTERRUPTED_DENIED (best-effort) in output" {
	build_fixture "$WORK/t.jsonl"
	run "$BREW_BASH" "$INTERRUPT_SCRIPT" --transcript "$WORK/t.jsonl"
	[ "$status" -eq 0 ]
	printf '%s\n' "$output" | grep -q 'best-effort'
}

@test "--threshold-ms 1000 reclassifies 2000ms pair as INTERRUPTED_APPROVED" {
	# Fixture with only one pair: delta 2000ms, null permissionMode
	: >"$WORK/t2.jsonl"
	make_pair "$WORK/t2.jsonl" "toolu_ff06" "Bash" "git log --oneline" \
		"2026-08-09T10:00:10.000Z" "2026-08-09T10:00:12.000Z" ""

	# Default threshold (4000ms): classified as UNLISTED_FAST
	run "$BREW_BASH" "$INTERRUPT_SCRIPT" --transcript "$WORK/t2.jsonl"
	[ "$status" -eq 0 ]
	printf '%s\n' "$output" | grep -q 'Unlisted fast'

	# With --threshold-ms 1000: same pair classified as INTERRUPTED_APPROVED
	run "$BREW_BASH" "$INTERRUPT_SCRIPT" --transcript "$WORK/t2.jsonl" --threshold-ms 1000
	[ "$status" -eq 0 ]
	printf '%s\n' "$output" | grep -q 'Interrupted (approved'
}
