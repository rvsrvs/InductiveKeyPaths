#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for .claude/hooks/block-zsh-hazards.sh — the PreToolUse(Bash) guardrail
# that denies zsh-hazardous constructs in raw Bash-tool commands (the tool shell
# is zsh, not brew bash-5, so bash-isms mis-run silently).
#
# The hook reads the Claude Code hook payload as JSON on stdin and, on a
# hazardous command, emits a `{"hookSpecificOutput": {…, "permissionDecision":
# "deny", …}}` object on stdout; otherwise it prints nothing and exits 0. Each
# test feeds a `.tool_input.command` and asserts deny (blocked) vs. allow (silent
# pass) across the bounded hazard set the plan names.
load 'lib/test-utils.bash'

HOOK="${BATS_TEST_DIRNAME}/../../hooks/block-zsh-hazards.sh"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

# run_hook <command>
# Builds the minimal hook JSON payload for the given Bash command and runs the hook
# on it under brew bash 5 (never bare bash / stock 3.2).
run_hook() {
    local cmd="$1" payload
    payload="$(jq -cn --arg c "$cmd" '{tool_input: {command: $c}}')"
    run "$BREW_BASH" -c 'printf "%s" "$1" | '"$BREW_BASH"' "$2"' _ "$payload" "$HOOK"
}

# assert_deny — the last run emitted a deny decision.
assert_deny() {
    [ "$status" -eq 0 ]
    [[ "$output" == *'"permissionDecision":"deny"'* || "$output" == *'"permissionDecision": "deny"'* ]]
}

# assert_allow — the last run had no opinion (silent, exit 0, empty stdout).
assert_allow() {
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

# ---------------------------------------------------------------------------
# DENY: the bounded zsh-hazard set
# ---------------------------------------------------------------------------

@test "deny: mapfile -t A < f" {
    run_hook "mapfile -t A < f"
    assert_deny
}

@test "deny: readarray -t A < f" {
    run_hook "readarray -t A < f"
    assert_deny
}

@test "deny: mapfile after a shell separator" {
    run_hook "cd /tmp && mapfile -t A < f"
    assert_deny
}

@test "deny: status= assignment (read-only special)" {
    run_hook 'status=$(git rev-parse HEAD)'
    assert_deny
}

@test "deny: path= assignment (read-only special)" {
    run_hook "path=/tmp/foo"
    assert_deny
}

@test "deny: unguarded array expansion into --fix" {
    run_hook 'markdownlint --fix "${files[@]}"'
    assert_deny
}

@test "deny: unguarded array expansion into rm" {
    run_hook 'rm "${arr[@]}"'
    assert_deny
}

@test "deny: unguarded array expansion into --restore" {
    run_hook 'git checkout --restore "${paths[@]}"'
    assert_deny
}

# ---------------------------------------------------------------------------
# ALLOW: safe / unrelated commands
# ---------------------------------------------------------------------------

@test "allow: plain git status" {
    run_hook "git status"
    assert_allow
}

@test "allow: git status --porcelain" {
    run_hook "git status --porcelain"
    assert_allow
}

@test "allow: single brew-bash script invocation" {
    run_hook "/opt/homebrew/bin/bash .claude/scripts/tests/run-tests.sh"
    assert_allow
}

@test "allow: guarded non-empty array into rm" {
    run_hook '[[ ${#a[@]} -gt 0 ]] && rm "${a[@]}"'
    assert_allow
}

@test "allow: guarded (-ne 0) non-empty array into --fix" {
    run_hook '[[ ${#files[@]} -ne 0 ]] && markdownlint --fix "${files[@]}"'
    assert_allow
}

@test "allow: a path in an argument (not a path= assignment)" {
    run_hook "ls path/to/file"
    assert_allow
}

@test "allow: while-read loop (the sanctioned bash-3.2-safe form)" {
    run_hook 'while IFS= read -r x; do arr+=("$x"); done < f'
    assert_allow
}

@test "allow: plain rm of a literal path (no array expansion)" {
    run_hook "rm /tmp/scratch"
    assert_allow
}

@test "allow: non-hazardous command" {
    run_hook "echo hello"
    assert_allow
}

@test "allow: empty command (non-Bash tool)" {
    run_hook ""
    assert_allow
}
