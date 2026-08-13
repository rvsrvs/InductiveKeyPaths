#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for .claude/scripts/session-allowlist-update.sh
#
# Covers:
#   add      — new pattern added; appears once in .permissions.allow
#   idempotent — same pattern added again; still appears once (Skipped)
#   json     — output JSON remains valid after each operation
#   restore  — original settings file is intact after the test

load 'lib/test-utils.bash'
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
	ALLOWLIST_SCRIPT="$(git -C "${BATS_TEST_DIRNAME}" rev-parse --show-toplevel)/.claude/scripts/session-allowlist-update.sh"
	WORK="$(mktemp -d)"
	# Create a minimal settings.json fixture with an existing allow entry
	SETTINGS="$WORK/settings.json"
	printf '{"permissions":{"allow":["Bash(git status)"]}}\n' >"$SETTINGS"
	# Keep a backup to restore after each test
	cp "$SETTINGS" "$WORK/settings.json.orig"
}

teardown() { rm -rf "$WORK"; }

# ---------------------------------------------------------------------------
# Helper — restore settings fixture to its original state
# ---------------------------------------------------------------------------
restore_settings() {
	cp "$WORK/settings.json.orig" "$SETTINGS"
}

# ---------------------------------------------------------------------------
# Tests
# ---------------------------------------------------------------------------

@test "add: new pattern appears once in .permissions.allow" {
	run "$BREW_BASH" "$ALLOWLIST_SCRIPT" --settings "$SETTINGS" "Bash(git log *)"
	[ "$status" -eq 0 ]
	count=$(jq '.permissions.allow | map(select(. == "Bash(git log *)")) | length' "$SETTINGS")
	[ "$count" -eq 1 ]
	restore_settings
}

@test "add: output prints 'Added' for new pattern" {
	run "$BREW_BASH" "$ALLOWLIST_SCRIPT" --settings "$SETTINGS" "Bash(git log *)"
	[ "$status" -eq 0 ]
	printf '%s\n' "$output" | grep -q 'Added'
	restore_settings
}

@test "idempotent: adding the same pattern twice still appears once" {
	run "$BREW_BASH" "$ALLOWLIST_SCRIPT" --settings "$SETTINGS" "Bash(git diff *)"
	[ "$status" -eq 0 ]
	run "$BREW_BASH" "$ALLOWLIST_SCRIPT" --settings "$SETTINGS" "Bash(git diff *)"
	[ "$status" -eq 0 ]
	count=$(jq '.permissions.allow | map(select(. == "Bash(git diff *)")) | length' "$SETTINGS")
	[ "$count" -eq 1 ]
	restore_settings
}

@test "idempotent: second run prints 'Skipped'" {
	run "$BREW_BASH" "$ALLOWLIST_SCRIPT" --settings "$SETTINGS" "Bash(git show *)"
	[ "$status" -eq 0 ]
	run "$BREW_BASH" "$ALLOWLIST_SCRIPT" --settings "$SETTINGS" "Bash(git show *)"
	[ "$status" -eq 0 ]
	printf '%s\n' "$output" | grep -q 'Skipped'
	restore_settings
}

@test "json: settings file remains valid JSON after adding a pattern" {
	run "$BREW_BASH" "$ALLOWLIST_SCRIPT" --settings "$SETTINGS" "Bash(ls -la)"
	[ "$status" -eq 0 ]
	run jq . "$SETTINGS"
	[ "$status" -eq 0 ]
	restore_settings
}

@test "json: settings file remains valid JSON after idempotent re-add" {
	run "$BREW_BASH" "$ALLOWLIST_SCRIPT" --settings "$SETTINGS" "Bash(pwd)"
	[ "$status" -eq 0 ]
	run "$BREW_BASH" "$ALLOWLIST_SCRIPT" --settings "$SETTINGS" "Bash(pwd)"
	[ "$status" -eq 0 ]
	run jq . "$SETTINGS"
	[ "$status" -eq 0 ]
	restore_settings
}

@test "restore: original pre-existing pattern still present after operations" {
	run "$BREW_BASH" "$ALLOWLIST_SCRIPT" --settings "$SETTINGS" "Bash(echo hello)"
	[ "$status" -eq 0 ]
	count=$(jq '.permissions.allow | map(select(. == "Bash(git status)")) | length' "$SETTINGS")
	[ "$count" -eq 1 ]
	restore_settings
}
