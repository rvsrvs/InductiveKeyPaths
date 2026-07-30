#!/usr/bin/env bats
# Tests for .claude/hooks/block-scripting-language-policy.sh — the PreToolUse
# guardrail that denies a non-harness `.js` write (Edit/Write) and a python/perl
# Bash invocation (Plan 2026-07-30-coding-standards-split, Phase 11 / D5).
#
# The hook reads the Claude Code hook payload as JSON on stdin and, on a violation,
# emits a `{"hookSpecificOutput": {…, "permissionDecision": "deny", …}}` object on
# stdout; otherwise it prints nothing and exits 0.
load 'lib/test-utils.bash'

HOOK="${BATS_TEST_DIRNAME}/../../hooks/block-scripting-language-policy.sh"

# run_write <file_path> [tool]  — payload for an Edit/Write to file_path.
run_write() {
    local fp="$1" tool="${2:-Write}" payload
    payload="$(jq -cn --arg t "$tool" --arg f "$fp" '{tool_name: $t, tool_input: {file_path: $f}}')"
    run bash -c 'printf "%s" "$1" | bash "$2"' _ "$payload" "$HOOK"
}

# run_bash <command>  — payload for a Bash tool command.
run_bash() {
    local cmd="$1" payload
    payload="$(jq -cn --arg c "$cmd" '{tool_name: "Bash", tool_input: {command: $c}}')"
    run bash -c 'printf "%s" "$1" | bash "$2"' _ "$payload" "$HOOK"
}

assert_deny() {
    [ "$status" -eq 0 ]
    [[ "$output" == *'"permissionDecision": "deny"'* || "$output" == *'"permissionDecision":"deny"'* ]]
}

assert_allow() {
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

# --- Facet (b): JavaScript is harness-only ---

@test "deny: Write to a .js outside .claude/workflows/" {
    run_write "src/tool.js"
    assert_deny
}

@test "deny: Edit to a skill scripts/*.js" {
    run_write ".claude/skills/foo/scripts/x.js" "Edit"
    assert_deny
}

@test "allow: Write to a .js under .claude/workflows/" {
    run_write ".claude/workflows/land.js"
    assert_allow
}

@test "allow: Write to a non-.js file" {
    run_write "docs/notes.md"
    assert_allow
}

# --- Facet (c): no python/perl invocation ---

@test "deny: Bash invoking python" {
    run_bash "python foo.py"
    assert_deny
}

@test "deny: Bash invoking python3" {
    run_bash "python3 -c 'print(1)'"
    assert_deny
}

@test "deny: Bash invoking perl" {
    run_bash "perl -e 'print 1'"
    assert_deny
}

@test "deny: python after a shell separator" {
    run_bash "cd /tmp && python script.py"
    assert_deny
}

@test "allow: a path merely containing 'python' is not an invocation" {
    run_bash "ls /usr/bin/python-shim.txt"
    assert_allow
}

@test "allow: an unrelated Bash command" {
    run_bash "git status"
    assert_allow
}

# --- Other tools are ignored ---

@test "allow: a Read tool payload is ignored" {
    payload="$(jq -cn '{tool_name: "Read", tool_input: {file_path: "x.js"}}')"
    run bash -c 'printf "%s" "$1" | bash "$2"' _ "$payload" "$HOOK"
    assert_allow
}
