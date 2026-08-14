#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for .claude/hooks/block-master-push.sh — the PreToolUse(Bash) guardrail
# that denies any `git push` whose refspec resolves to `master`.
#
# The hook reads the Claude Code hook payload as JSON on stdin and, on a
# master-targeting push, emits a `{"hookSpecificOutput": {…, "permissionDecision":
# "deny", …}}` object on stdout; otherwise it prints nothing and exits 0. Each test
# feeds a `.tool_input.command` and asserts deny (blocked) vs. allow (silent pass)
# across the full refspec matrix the plan names.
load 'lib/test-utils.bash'

HOOK="${BATS_TEST_DIRNAME}/../../hooks/block-master-push.sh"
# shellcheck disable=SC2034  # BREW_BASH may also come from lib/test-utils.bash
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
    [[ "$output" == *'"permissionDecision": "deny"'* || "$output" == *'"permissionDecision":"deny"'* ]]
}

# assert_allow — the last run had no opinion (silent, exit 0, empty stdout).
assert_allow() {
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

# ---------------------------------------------------------------------------
# DENY: every master-targeting push form
# ---------------------------------------------------------------------------

@test "deny: git push origin master" {
    run_hook "git push origin master"
    assert_deny
}

@test "deny: git push origin HEAD:master" {
    run_hook "git push origin HEAD:master"
    assert_deny
}

@test "deny: git push origin :master (delete)" {
    run_hook "git push origin :master"
    assert_deny
}

@test "deny: git push origin refs/heads/master" {
    run_hook "git push origin refs/heads/master"
    assert_deny
}

@test "deny: git push origin HEAD:refs/heads/master" {
    run_hook "git push origin HEAD:refs/heads/master"
    assert_deny
}

@test "deny: git push --force origin master" {
    run_hook "git push --force origin master"
    assert_deny
}

@test "deny: git push -f origin HEAD:master" {
    run_hook "git push -f origin HEAD:master"
    assert_deny
}

@test "deny: git push --force-with-lease origin master" {
    run_hook "git push --force-with-lease origin master"
    assert_deny
}

@test "deny: master push after a shell separator" {
    run_hook "git fetch origin && git push origin HEAD:master"
    assert_deny
}

# ---------------------------------------------------------------------------
# ALLOW: worktree-branch and tag pushes, and non-push commands
# ---------------------------------------------------------------------------

@test "allow: git push origin wt/claude" {
    run_hook "git push origin wt/claude"
    assert_allow
}

@test "allow: git push --force-with-lease origin wt/claude" {
    run_hook "git push --force-with-lease origin wt/claude"
    assert_allow
}

@test "allow: git push origin \$(git rev-parse --abbrev-ref HEAD)" {
    run_hook 'git push origin $(git rev-parse --abbrev-ref HEAD)'
    assert_allow
}

@test "allow: tag ref push git push origin 0.3.11" {
    run_hook "git push origin 0.3.11"
    assert_allow
}

@test "allow: tag ref push git push origin refs/tags/0.3.11" {
    run_hook "git push origin refs/tags/0.3.11"
    assert_allow
}

@test "allow: branch named master-safe is not a master target" {
    run_hook "git push origin master-safe"
    assert_allow
}

@test "allow: non-push git command mentioning master" {
    run_hook "git log origin/master"
    assert_allow
}

@test "allow: non-git command" {
    run_hook "echo push to master"
    assert_allow
}

@test "allow: empty command (non-Bash tool)" {
    run_hook ""
    assert_allow
}

@test "allow: HEAD:master against a GitHub wiki remote" {
    # push-wiki.sh publishes the separate *.wiki.git remote; not the code master (bug 61253e3).
    BLOCK_MASTER_PUSH_REMOTE_URL="git@github.com:rvsrvs/InductiveKeyPaths.wiki.git" \
        run_hook "git push origin HEAD:master"
    assert_allow
}

@test "allow: HEAD:master against https wiki remote" {
    BLOCK_MASTER_PUSH_REMOTE_URL="https://github.com/rvsrvs/InductiveKeyPaths.wiki.git" \
        run_hook "git push origin HEAD:master"
    assert_allow
}

@test "deny: HEAD:master against the code remote even when env override names it" {
    BLOCK_MASTER_PUSH_REMOTE_URL="git@github.com:rvsrvs/InductiveKeyPaths.git" \
        run_hook "git push origin HEAD:master"
    assert_deny
}
