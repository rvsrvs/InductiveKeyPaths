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
