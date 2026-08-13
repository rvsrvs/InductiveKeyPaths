#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for portable-pack deploy.sh --verify mode.
#
# Phase 4 — Drift Guard: verify.bats (RED before implementation, GREEN after)
#
# Judge cases (from plan 2026-08-10-portable-pack-deployment Phase 4):
#   1. After an out-of-band edit to a deployed artifact, --verify exits non-zero
#      and names the drifted path. A clean deploy exits zero.
#   2. --verify reports non-zero when the provenance source commit differs from
#      the current source commit (stale deployment).
#
# Terminology:
#   DRIFT   — a deployed file was edited after deployment (content differs from source)
#   STALE   — the provenance stamp's source_commit differs from the commit passed to
#             --verify (source changed since the last deploy; re-deploy needed)

load 'lib/test-utils.bash'
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

# ---------------------------------------------------------------------------
# setup / teardown
# ---------------------------------------------------------------------------
setup() {
	DEPLOY_DIR="$(mktemp -d)"
	SOURCE_CLAUDE_DIR="$_CLAUDE_DIR"
	TEST_TIMESTAMP="2026-08-10T00:00:00Z"
	TEST_COMMIT="aaaa0000000000000000000000000000aaaa0000"
	OTHER_COMMIT="bbbb1111111111111111111111111111bbbb1111"
}

teardown() {
	rm -rf "$DEPLOY_DIR"
	unset DEPLOY_DIR SOURCE_CLAUDE_DIR TEST_TIMESTAMP TEST_COMMIT OTHER_COMMIT
}

# ---------------------------------------------------------------------------
# Helper: run a fresh deploy into DEPLOY_DIR
# ---------------------------------------------------------------------------
_do_deploy() {
	"$BREW_BASH" "$DEPLOY_SH" \
		--config-dir "$DEPLOY_DIR" \
		--source-dir "$SOURCE_CLAUDE_DIR" \
		--commit "$TEST_COMMIT" \
		--timestamp "$TEST_TIMESTAMP"
}

# ---------------------------------------------------------------------------
# Judge 1: DRIFT — out-of-band edit detected by --verify
# ---------------------------------------------------------------------------

@test "verify: exits 0 when deployed set is in sync (no drift, no staleness)" {
	_do_deploy

	run "$BREW_BASH" "$DEPLOY_SH" \
		--verify \
		--config-dir "$DEPLOY_DIR" \
		--source-dir "$SOURCE_CLAUDE_DIR" \
		--commit "$TEST_COMMIT" \
		--timestamp "$TEST_TIMESTAMP"
	[ "$status" -eq 0 ]
}

@test "verify: exits non-zero and names path after out-of-band edit to deployed artifact" {
	# Deploy cleanly
	_do_deploy

	# Mutate a deployed shared script out-of-band (simulating a user editing ~/.claude directly)
	local drifted_file
	drifted_file="$(find "$DEPLOY_DIR/scripts" -name "*.sh" | sort | head -1)"
	if [[ -z "$drifted_file" ]]; then
		skip "no scripts deployed — cannot test drift"
	fi
	printf '\n# out-of-band edit — drift\n' >>"$drifted_file"

	# --verify must exit non-zero
	run "$BREW_BASH" "$DEPLOY_SH" \
		--verify \
		--config-dir "$DEPLOY_DIR" \
		--source-dir "$SOURCE_CLAUDE_DIR" \
		--commit "$TEST_COMMIT" \
		--timestamp "$TEST_TIMESTAMP"
	[ "$status" -ne 0 ]

	# Output must contain the word "DRIFT" (or "drift") and name the modified path
	local output_text
	output_text="${output}"
	printf '%s\n' "${lines[@]}" | grep -qi "drift"
}

@test "verify: output names the drifted file path" {
	# Deploy cleanly
	_do_deploy

	# Mutate a deployed shared script
	local drifted_file
	drifted_file="$(find "$DEPLOY_DIR/scripts" -name "*.sh" | sort | head -1)"
	if [[ -z "$drifted_file" ]]; then
		skip "no scripts deployed — cannot test drift"
	fi
	local drifted_name
	drifted_name="$(basename "$drifted_file")"
	printf '\n# out-of-band edit\n' >>"$drifted_file"

	run "$BREW_BASH" "$DEPLOY_SH" \
		--verify \
		--config-dir "$DEPLOY_DIR" \
		--source-dir "$SOURCE_CLAUDE_DIR" \
		--commit "$TEST_COMMIT" \
		--timestamp "$TEST_TIMESTAMP"
	[ "$status" -ne 0 ]

	# Output must name the file that drifted
	printf '%s\n' "${lines[@]}" | grep -qF "$drifted_name"
}

# ---------------------------------------------------------------------------
# Judge 2: STALE — provenance commit differs from current source commit
# ---------------------------------------------------------------------------

@test "verify: exits non-zero when provenance commit differs from --commit (stale)" {
	# Deploy with TEST_COMMIT
	_do_deploy

	# Provenance now records TEST_COMMIT. Invoke --verify with a DIFFERENT commit,
	# simulating that the source has been updated since the last deploy.
	run "$BREW_BASH" "$DEPLOY_SH" \
		--verify \
		--config-dir "$DEPLOY_DIR" \
		--source-dir "$SOURCE_CLAUDE_DIR" \
		--commit "$OTHER_COMMIT" \
		--timestamp "$TEST_TIMESTAMP"
	[ "$status" -ne 0 ]
}

@test "verify: output contains 'STALE' when provenance commit is outdated" {
	# Deploy with TEST_COMMIT
	_do_deploy

	# Verify with a different (newer) commit
	run "$BREW_BASH" "$DEPLOY_SH" \
		--verify \
		--config-dir "$DEPLOY_DIR" \
		--source-dir "$SOURCE_CLAUDE_DIR" \
		--commit "$OTHER_COMMIT" \
		--timestamp "$TEST_TIMESTAMP"
	[ "$status" -ne 0 ]

	# Output must contain the word "STALE" (or "stale")
	printf '%s\n' "${lines[@]}" | grep -qi "stale"
}

@test "verify: distinguishes STALE from DRIFT in combined output" {
	# Deploy with TEST_COMMIT
	_do_deploy

	# Introduce both: an out-of-band edit AND a new commit SHA
	local drifted_file
	drifted_file="$(find "$DEPLOY_DIR/scripts" -name "*.sh" | sort | head -1)"
	if [[ -n "$drifted_file" ]]; then
		printf '\n# out-of-band edit\n' >>"$drifted_file"
	fi

	run "$BREW_BASH" "$DEPLOY_SH" \
		--verify \
		--config-dir "$DEPLOY_DIR" \
		--source-dir "$SOURCE_CLAUDE_DIR" \
		--commit "$OTHER_COMMIT" \
		--timestamp "$TEST_TIMESTAMP"
	[ "$status" -ne 0 ]

	# Output must contain both STALE and DRIFT labels
	printf '%s\n' "${lines[@]}" | grep -qi "stale"
	printf '%s\n' "${lines[@]}" | grep -qi "drift"
}

@test "verify: exits 0 when commit matches and no drift" {
	# Deploy with TEST_COMMIT
	_do_deploy

	# Verify with the SAME commit — should pass
	run "$BREW_BASH" "$DEPLOY_SH" \
		--verify \
		--config-dir "$DEPLOY_DIR" \
		--source-dir "$SOURCE_CLAUDE_DIR" \
		--commit "$TEST_COMMIT" \
		--timestamp "$TEST_TIMESTAMP"
	[ "$status" -eq 0 ]
}

@test "verify: exits non-zero when provenance file is missing" {
	# Deploy first to get files
	_do_deploy

	# Remove provenance stamp (simulating a corrupt/partial deploy)
	rm -f "$DEPLOY_DIR/.portable-pack-provenance"

	run "$BREW_BASH" "$DEPLOY_SH" \
		--verify \
		--config-dir "$DEPLOY_DIR" \
		--source-dir "$SOURCE_CLAUDE_DIR" \
		--commit "$TEST_COMMIT" \
		--timestamp "$TEST_TIMESTAMP"
	[ "$status" -ne 0 ]
}
