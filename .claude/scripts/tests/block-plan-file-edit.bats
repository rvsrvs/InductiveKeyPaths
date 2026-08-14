#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for .claude/hooks/block-plan-file-edit.sh — the PreToolUse guardrail that
# denies a direct Edit/Write/MultiEdit against an EXISTING plans/*.md or
# plans/INDEX.md (bug cdc688b item 4): those files are generated projections of
# the kind:plan git-bug graph (Decision D6) and a hand-edit is silently reverted
# on the next plan-project.sh regeneration.
#
# The hook reads the Claude Code hook payload as JSON on stdin and, on a match,
# emits a `{"hookSpecificOutput": {…, "permissionDecision": "deny", …}}` object on
# stdout; otherwise it prints nothing and exits 0.
load 'lib/test-utils.bash'

HOOK="${BATS_TEST_DIRNAME}/../../hooks/block-plan-file-edit.sh"
BREW_BASH="/opt/homebrew/bin/bash"

setup() {
    TMP="$(mktemp -d)"
    mkdir -p "$TMP/plans"
    printf '# existing plan\n' >"$TMP/plans/2026-01-01-existing.md"
    printf '# INDEX\n' >"$TMP/plans/INDEX.md"
}

teardown() {
    rm -rf "$TMP"
}

# run_hook <tool> <file_path> — payload for an Edit/Write/MultiEdit/Bash tool call.
run_hook() {
    local tool="$1" fp="$2" payload
    if [[ "$tool" == "Bash" ]]; then
        payload="$(jq -cn --arg t "$tool" --arg c "$fp" '{tool_name: $t, tool_input: {command: $c}}')"
    else
        payload="$(jq -cn --arg t "$tool" --arg f "$fp" '{tool_name: $t, tool_input: {file_path: $f}}')"
    fi
    # shellcheck disable=SC2016  # deliberate partial single-quoting to splice $BREW_BASH into the -c string
    run "$BREW_BASH" -c 'printf "%s" "$1" | '"$BREW_BASH"' "$2"' _ "$payload" "$HOOK"
}

assert_deny() {
    [ "$status" -eq 0 ]
    [[ "$output" == *'"permissionDecision": "deny"'* || "$output" == *'"permissionDecision":"deny"'* ]]
}

assert_allow() {
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

# --- Existing plans/*.md is denied for Edit/Write/MultiEdit ---

@test "deny: Edit an existing plans/*.md" {
    run_hook Edit "$TMP/plans/2026-01-01-existing.md"
    assert_deny
}

@test "deny: Write an existing plans/*.md" {
    run_hook Write "$TMP/plans/2026-01-01-existing.md"
    assert_deny
}

@test "deny: MultiEdit an existing plans/*.md" {
    run_hook MultiEdit "$TMP/plans/2026-01-01-existing.md"
    assert_deny
}

@test "deny: Edit an existing plans/INDEX.md" {
    run_hook Edit "$TMP/plans/INDEX.md"
    assert_deny
}

@test "deny: MultiEdit an existing plans/INDEX.md" {
    run_hook MultiEdit "$TMP/plans/INDEX.md"
    assert_deny
}

@test "deny reason references the git-bug write path" {
    run_hook Edit "$TMP/plans/2026-01-01-existing.md"
    [[ "$output" == *"plan-reimport.sh"* ]]
    [[ "$output" == *"plan-project.sh"* ]]
}

# --- Allowlist: first-time creation (plan-create) ---

@test "allow: Write a brand-new plans/*.md that does not yet exist" {
    run_hook Write "$TMP/plans/2099-01-01-brand-new-plan.md"
    assert_allow
}

@test "deny: Edit a brand-new plans/*.md path (Edit never creates — treat as a real attempt on an existing file expectation)" {
    run_hook Edit "$TMP/plans/2099-01-01-brand-new-plan.md"
    assert_deny
}

# --- Non-matching paths / tools are untouched ---

@test "allow: Edit an unrelated Swift file" {
    run_hook Edit "$TMP/Sources/Foo.swift"
    assert_allow
}

@test "allow: Write a markdown file outside plans/" {
    run_hook Write "$TMP/docs/notes.md"
    assert_allow
}

@test "allow: Bash tool is not matched at all" {
    run_hook Bash "cat $TMP/plans/INDEX.md"
    assert_allow
}

@test "allow: empty file_path is a no-op" {
    payload='{"tool_name":"Write","tool_input":{}}'
    # shellcheck disable=SC2016  # deliberate partial single-quoting to splice $BREW_BASH into the -c string
    run "$BREW_BASH" -c 'printf "%s" "$1" | '"$BREW_BASH"' "$2"' _ "$payload" "$HOOK"
    assert_allow
}
