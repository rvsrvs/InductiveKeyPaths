#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for .claude/hooks/block-scripting-language-policy.sh — the PreToolUse
# guardrail that denies a non-harness `.js` write (Edit/Write), python/perl Bash
# invocations, and tool-shell violations (bare bash / /bin/bash / zsh / unwrapped
# mapfile) — Plan 2026-07-30-coding-standards-split Phase 11 / D5 + bash-5 harden.
#
# The hook reads the Claude Code hook payload as JSON on stdin and, on a violation,
# emits a `{"hookSpecificOutput": {…, "permissionDecision": "deny", …}}` object on
# stdout; otherwise it prints nothing and exits 0.
load 'lib/test-utils.bash'

HOOK="${BATS_TEST_DIRNAME}/../../hooks/block-scripting-language-policy.sh"
BREW_BASH="/opt/homebrew/bin/bash"

# run_write <file_path> [tool]  — payload for an Edit/Write to file_path.
run_write() {
    local fp="$1" tool="${2:-Write}" payload
    payload="$(jq -cn --arg t "$tool" --arg f "$fp" '{tool_name: $t, tool_input: {file_path: $f}}')"
    # shellcheck disable=SC2016  # deliberate partial single-quoting to splice $BREW_BASH into the -c string
    run "$BREW_BASH" -c 'printf "%s" "$1" | '"$BREW_BASH"' "$2"' _ "$payload" "$HOOK"
}

# run_bash <command>  — payload for a Bash tool command.
run_bash() {
    local cmd="$1" payload
    payload="$(jq -cn --arg c "$cmd" '{tool_name: "Bash", tool_input: {command: $c}}')"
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

@test "deny: python after a semicolon separator" {
    run_bash "cd /tmp; python script.py"
    assert_deny
}

@test "allow: a path merely containing 'python' is not an invocation" {
    run_bash "ls /usr/bin/python-shim.txt"
    assert_allow
}

@test "allow: python as a mid-line word (grep) is not an invocation" {
    run_bash "grep python file.txt"
    assert_allow
}

@test "allow: python inside a quoted commit message is not an invocation" {
    run_bash 'git commit -m "add python support"'
    assert_allow
}

@test "allow: perl inside single-quoted argument is not an invocation" {
    run_bash "echo 'learn perl later'"
    assert_allow
}

@test "allow: an unrelated Bash command" {
    run_bash "git status"
    assert_allow
}

@test "allow: brew bash-5 explicit path" {
    run_bash "/opt/homebrew/bin/bash -c 'echo ok'"
    assert_allow
}

# --- Facet (d): never zsh / never stock bash 3.2 / never bare bash / no raw mapfile ---

@test "deny: bare bash invocation" {
    run_bash "bash script.sh"
    assert_deny
}

@test "deny: stock /bin/bash invocation" {
    run_bash "/bin/bash -c 'echo no'"
    assert_deny
}

@test "deny: zsh invocation" {
    run_bash "zsh -c 'echo no'"
    assert_deny
}

@test "deny: /bin/zsh invocation" {
    run_bash "/bin/zsh -c 'echo no'"
    assert_deny
}

@test "deny: mapfile in raw tool shell without brew bash" {
    run_bash "mapfile -t ARR < /tmp/x"
    assert_deny
}

@test "deny: readarray in raw tool shell without brew bash" {
    run_bash "readarray -t ARR < /tmp/x"
    assert_deny
}

@test "allow: mapfile under brew bash -c" {
    run_bash "/opt/homebrew/bin/bash -c 'mapfile -t ARR < /dev/null; echo ok'"
    assert_allow
}

@test "allow: bare bash token only as part of brew path is not a bare invoke" {
    # after strip of /opt/homebrew/bin/bash, no bare bash remains
    run_bash "/opt/homebrew/bin/bash .claude/scripts/cli-preflight.sh"
    assert_allow
}

# --- Other tools are ignored ---

@test "allow: a Read tool payload is ignored" {
    payload="$(jq -cn '{tool_name: "Read", tool_input: {file_path: "x.js"}}')"
    # shellcheck disable=SC2016  # deliberate partial single-quoting to splice $BREW_BASH into the -c string
    run "$BREW_BASH" -c 'printf "%s" "$1" | '"$BREW_BASH"' "$2"' _ "$payload" "$HOOK"
    assert_allow
}
