#!/usr/bin/env bats
# Tests for plan-review/scripts/workflow-budget.sh — HARD CAP of 2 workflow runs.
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
	SCRIPT="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)/scripts/workflow-budget.sh"
	export PLAN_REVIEW_BUDGET_DIR
	PLAN_REVIEW_BUDGET_DIR="$(mktemp -d)"
	PLAN_SLUG="test-plan-budget-fixture"
}

teardown() {
	rm -rf "$PLAN_REVIEW_BUDGET_DIR"
}

@test "status starts at COUNT=0 REMAINING=2" {
	run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_SLUG" status
	[ "$status" -eq 0 ]
	[[ "$output" == *"COUNT=0"* ]]
	[[ "$output" == *"MAX=2"* ]]
	[[ "$output" == *"REMAINING=2"* ]]
}

@test "tick twice succeeds; third tick exits 3" {
	run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_SLUG" tick
	[ "$status" -eq 0 ]
	[[ "$output" == *"COUNT=1"* ]]
	[[ "$output" == *"REMAINING=1"* ]]

	run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_SLUG" tick
	[ "$status" -eq 0 ]
	[[ "$output" == *"COUNT=2"* ]]
	[[ "$output" == *"REMAINING=0"* ]]

	run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_SLUG" tick
	[ "$status" -eq 3 ]
	[[ "$output" == *"budget exhausted"* ]] || [[ "$output" == *"HARD CAP"* ]]
}

@test "reset clears budget" {
	"$BREW_BASH" "$SCRIPT" --plan "$PLAN_SLUG" tick
	"$BREW_BASH" "$SCRIPT" --plan "$PLAN_SLUG" tick
	run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_SLUG" tick
	[ "$status" -eq 3 ]

	run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_SLUG" reset
	[ "$status" -eq 0 ]
	[[ "$output" == *"COUNT=0"* ]]

	run "$BREW_BASH" "$SCRIPT" --plan "$PLAN_SLUG" tick
	[ "$status" -eq 0 ]
	[[ "$output" == *"COUNT=1"* ]]
}

@test "missing --plan fails" {
	run "$BREW_BASH" "$SCRIPT" tick
	[ "$status" -eq 1 ]
}
