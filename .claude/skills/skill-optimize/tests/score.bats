#!/usr/bin/env bats
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
	ROOT="$(git rev-parse --show-toplevel)"
	SCORE="$ROOT/.claude/skills/skill-optimize/scripts/score.sh"
}

@test "no args prints usage and exits 1" {
	run "$BREW_BASH" "$SCORE"
	[ "$status" -eq 1 ]
	[[ "$output" == *"Usage: score.sh <skill> <candidate-path> [<N>] [--oracle-mode swift]"* ]]
}

@test "candidate-path not found exits 1" {
	run "$BREW_BASH" "$SCORE" law-verify /no/such/SKILL.md
	[ "$status" -eq 1 ]
	[[ "$output" == *"candidate-path not found"* ]]
}

@test "corpus directory missing exits 1" {
	tmp="$(mktemp)"
	echo '# candidate' >"$tmp"
	run "$BREW_BASH" "$SCORE" no-such-skill "$tmp"
	rm -f "$tmp"
	[ "$status" -eq 1 ]
	[[ "$output" == *"corpus directory not found"* ]]
}

@test "--oracle-mode requires an argument" {
	run "$BREW_BASH" "$SCORE" law-verify /dev/null --oracle-mode
	[ "$status" -eq 1 ]
	[[ "$output" == *"--oracle-mode requires an argument"* ]]
}

@test "--oracle-mode rejects a non-swift value" {
	run "$BREW_BASH" "$SCORE" law-verify /dev/null --oracle-mode python
	[ "$status" -eq 1 ]
	[[ "$output" == *"unknown --oracle-mode value"* ]]
}

@test "unknown flag exits 1" {
	run "$BREW_BASH" "$SCORE" law-verify /dev/null --nope
	[ "$status" -eq 1 ]
	[[ "$output" == *"unknown flag"* ]]
}

@test "positional round N is accepted before candidate-path validation" {
	run "$BREW_BASH" "$SCORE" law-verify /no/such/SKILL.md 3
	[ "$status" -eq 1 ]
	[[ "$output" == *"candidate-path not found"* ]]
}

@test "deferred scoring writes score.json and traces for a hermetic corpus" {
	ROOT="$(git rev-parse --show-toplevel)"
	local src fake cand
	src="$ROOT/.claude/skills/skill-optimize/scripts"
	fake="$(mktemp -d)"
	mkdir -p "$fake/scripts/lib" "$fake/corpus/bats-fixture/heldout/item-01"
	cp "$src/score.sh" "$src/store-traces.sh" "$src/token-count.sh" "$fake/scripts/"
	cp "$src/lib/score-args-lib.sh" "$src/lib/score-item-lib.sh" "$fake/scripts/lib/"
	printf '%s\n' '# fixture candidate' >"$fake/corpus/bats-fixture/heldout/item-01/input.md"
	cand="$fake/candidate.md"
	printf '%s\n' '# candidate SKILL' >"$cand"
	run "$BREW_BASH" "$fake/scripts/score.sh" bats-fixture "$cand" 1
	[ "$status" -eq 0 ]
	[[ "$output" == *"score.json written"* ]]
	[ -f "$fake/corpus/bats-fixture/candidates/round-1/score.json" ]
	[ -f "$fake/corpus/bats-fixture/candidates/round-1/candidate.md" ]
	[ -f "$fake/corpus/bats-fixture/candidates/round-1/traces/item-01/build.txt" ]
	[ -f "$fake/corpus/bats-fixture/candidates/round-1/traces/item-01/oracle.txt" ]
	grep -q '"skill": "bats-fixture"' "$fake/corpus/bats-fixture/candidates/round-1/score.json"
	grep -q '"total_items": 1' "$fake/corpus/bats-fixture/candidates/round-1/score.json"
	grep -q 'oracle: SKIP' "$fake/corpus/bats-fixture/candidates/round-1/traces/item-01/oracle.txt"
	rm -rf "$fake"
}

@test "--oracle-mode swift records a failing compile as FAIL for a clean oracle" {
	ROOT="$(git rev-parse --show-toplevel)"
	command -v swiftc >/dev/null 2>&1 || skip "swiftc not available"
	local src fake cand
	src="$ROOT/.claude/skills/skill-optimize/scripts"
	fake="$(mktemp -d)"
	mkdir -p "$fake/scripts/lib" "$fake/corpus/bats-fixture/heldout/item-01"
	cp "$src/score.sh" "$src/store-traces.sh" "$src/token-count.sh" "$fake/scripts/"
	cp "$src/lib/score-args-lib.sh" "$src/lib/score-item-lib.sh" "$fake/scripts/lib/"
	printf '%s\n' 'this is not swift' >"$fake/corpus/bats-fixture/heldout/item-01/oracle.swift"
	cand="$fake/candidate.md"
	printf '%s\n' '# candidate SKILL' >"$cand"
	run "$BREW_BASH" "$fake/scripts/score.sh" bats-fixture "$cand" 1 --oracle-mode swift
	[ "$status" -eq 0 ]
	grep -q 'oracle: FAIL' "$fake/corpus/bats-fixture/candidates/round-1/traces/item-01/oracle.txt"
	# Non-mutation compile failure is recorded on the item; fails_broken is mutation-only.
	grep -q '"passes_correct": 0' "$fake/corpus/bats-fixture/candidates/round-1/score.json"
	grep -q '"total_items": 1' "$fake/corpus/bats-fixture/candidates/round-1/score.json"
	rm -rf "$fake"
}

@test "--oracle-mode swift records PASS when a clean oracle compiles" {
	ROOT="$(git rev-parse --show-toplevel)"
	command -v swiftc >/dev/null 2>&1 || skip "swiftc not available"
	local src fake cand
	src="$ROOT/.claude/skills/skill-optimize/scripts"
	fake="$(mktemp -d)"
	mkdir -p "$fake/scripts/lib" "$fake/corpus/bats-fixture/heldout/item-01"
	cp "$src/score.sh" "$src/store-traces.sh" "$src/token-count.sh" "$fake/scripts/"
	cp "$src/lib/score-args-lib.sh" "$src/lib/score-item-lib.sh" "$fake/scripts/lib/"
	printf '%s\n' '@main enum FixtureOracle { static func main() {} }' >"$fake/corpus/bats-fixture/heldout/item-01/oracle.swift"
	cand="$fake/candidate.md"
	printf '%s\n' '# candidate SKILL' >"$cand"
	run "$BREW_BASH" "$fake/scripts/score.sh" bats-fixture "$cand" 1 --oracle-mode swift
	[ "$status" -eq 0 ]
	grep -q 'oracle: PASS' "$fake/corpus/bats-fixture/candidates/round-1/traces/item-01/oracle.txt"
	grep -q '"passes_correct": 1' "$fake/corpus/bats-fixture/candidates/round-1/score.json"
	rm -rf "$fake"
}
