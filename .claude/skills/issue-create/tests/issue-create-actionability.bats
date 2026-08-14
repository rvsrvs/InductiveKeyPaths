#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for issue-create.sh actionability gate (Phase 1 of
# 2026-08-10-actionable-bug-filing).
#
# Judge properties:
#   issue_create_rejects_missing_owner
#   issue_create_rejects_missing_resolution_path
#   issue_create_rejects_missing_defer_horizon
#   issue_create_rejects_invalid_horizon
#   issue_create_body_contains_owner_line
#   issue_create_body_contains_resolution_line
#
# These tests are hermetic: the missing-arg tests never reach file-bug.sh or
# git-bug. The body-content tests intercept file-bug.sh with a stub.

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    SCRIPT="$ROOT/.claude/skills/issue-create/scripts/issue-create.sh"
}

# ---------------------------------------------------------------------------
# RED tests — all should FAIL before implementation (script missing new flags)
# ---------------------------------------------------------------------------

@test "issue_create_rejects_missing_owner" {
    # Call with resolution-path and defer-horizon but no --owner.
    run "$BREW_BASH" "$SCRIPT" \
        --kind bug \
        --title "Test bug title" \
        --resolution-path "Fix via PR" \
        --defer-horizon next-plan
    [ "$status" -ne 0 ]
    [[ "$output" == *"owner"* ]] || [[ "$stderr" == *"owner"* ]]
}

@test "issue_create_rejects_missing_resolution_path" {
    # Call with owner and defer-horizon but no --resolution-path.
    run "$BREW_BASH" "$SCRIPT" \
        --kind bug \
        --title "Test bug title" \
        --owner "rvsrvs" \
        --defer-horizon next-plan
    [ "$status" -ne 0 ]
    [[ "$output" == *"resolution"* ]] || [[ "$stderr" == *"resolution"* ]]
}

@test "issue_create_rejects_missing_defer_horizon" {
    # Call with owner and resolution-path but no --defer-horizon.
    run "$BREW_BASH" "$SCRIPT" \
        --kind bug \
        --title "Test bug title" \
        --owner "rvsrvs" \
        --resolution-path "Fix via PR"
    [ "$status" -ne 0 ]
    [[ "$output" == *"defer-horizon"* ]] || [[ "$stderr" == *"defer-horizon"* ]]
}

@test "issue_create_rejects_invalid_horizon" {
    # Call with an invalid defer-horizon value.
    run "$BREW_BASH" "$SCRIPT" \
        --kind bug \
        --title "Test bug title" \
        --owner "rvsrvs" \
        --resolution-path "Fix via PR" \
        --defer-horizon someday
    [ "$status" -ne 0 ]
    # Error message should list valid values
    [[ "$output" == *"next-session"* ]] || [[ "$stderr" == *"next-session"* ]] || \
    [[ "$output" == *"next-plan"* ]] || [[ "$stderr" == *"next-plan"* ]]
}

@test "issue_create_body_contains_owner_line" {
    # Stub file-bug.sh to capture the --body argument without calling git-bug.
    TMP_DIR="$(mktemp -d)"
    STUB_FILE_BUG="$TMP_DIR/file-bug.sh"
    CAPTURED_ARGS="$TMP_DIR/captured_args.txt"

    cat > "$STUB_FILE_BUG" <<'STUBEOF'
#!/opt/homebrew/bin/bash
# Stub: capture args and exit 0
printf '%s\n' "$@" > "$(dirname "$0")/captured_args.txt"
# Print a fake bug id so the caller doesn't error
echo "abc1234567890"
STUBEOF
    chmod +x "$STUB_FILE_BUG"

    # Patch FORCE_CREATE so dedup check is skipped.
    # We override FILE_BUG by symlinking dir — not possible directly; instead
    # use a wrapper that overrides the FILE_BUG path via env.
    # Since issue-create.sh builds FILE_BUG from DIR, we copy the script and
    # patch it, or we test via a wrapper that exports FORCE_CREATE=1 and
    # also patches the TRIAGE_DEDUP check.
    # Simpler: copy issue-create.sh to TMP_DIR and patch FILE_BUG reference.
    cp "$ROOT/.claude/skills/issue-create/scripts/issue-create.sh" "$TMP_DIR/issue-create.sh"
    sed -i '' "s|FILE_BUG=\"\$DIR/file-bug.sh\"|FILE_BUG=\"$STUB_FILE_BUG\"|" \
        "$TMP_DIR/issue-create.sh"
    # Also patch TRIAGE_DEDUP to a nonexistent path so dedup is skipped.
    sed -i '' 's|TRIAGE_DEDUP="\$DIR/../../../scripts/triage-dedup-check.sh"|TRIAGE_DEDUP="/nonexistent/triage-dedup-check.sh"|' \
        "$TMP_DIR/issue-create.sh"

    FORCE_CREATE=1 run "$BREW_BASH" "$TMP_DIR/issue-create.sh" \
        --kind bug \
        --title "A test bug" \
        --owner "rvsrvs" \
        --resolution-path "Fix via PR in next plan" \
        --defer-horizon next-plan \
        --force-create

    [ "$status" -eq 0 ]
    # The --body argument passed to file-bug.sh should contain "Owner:"
    grep -q "Owner:" "$CAPTURED_ARGS"

    rm -rf "$TMP_DIR"
}

@test "issue_create_body_contains_resolution_line" {
    TMP_DIR="$(mktemp -d)"
    STUB_FILE_BUG="$TMP_DIR/file-bug.sh"
    CAPTURED_ARGS="$TMP_DIR/captured_args.txt"

    cat > "$STUB_FILE_BUG" <<'STUBEOF'
#!/opt/homebrew/bin/bash
printf '%s\n' "$@" > "$(dirname "$0")/captured_args.txt"
echo "abc1234567890"
STUBEOF
    chmod +x "$STUB_FILE_BUG"

    cp "$ROOT/.claude/skills/issue-create/scripts/issue-create.sh" "$TMP_DIR/issue-create.sh"
    sed -i '' "s|FILE_BUG=\"\$DIR/file-bug.sh\"|FILE_BUG=\"$STUB_FILE_BUG\"|" \
        "$TMP_DIR/issue-create.sh"
    sed -i '' 's|TRIAGE_DEDUP="\$DIR/../../../scripts/triage-dedup-check.sh"|TRIAGE_DEDUP="/nonexistent/triage-dedup-check.sh"|' \
        "$TMP_DIR/issue-create.sh"

    FORCE_CREATE=1 run "$BREW_BASH" "$TMP_DIR/issue-create.sh" \
        --kind bug \
        --title "A test bug" \
        --owner "rvsrvs" \
        --resolution-path "Fix via PR in next plan" \
        --defer-horizon next-plan \
        --force-create

    [ "$status" -eq 0 ]
    grep -q "Resolution:" "$CAPTURED_ARGS"

    rm -rf "$TMP_DIR"
}
