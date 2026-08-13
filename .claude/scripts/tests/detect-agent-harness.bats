#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    SCRIPT="$(git rev-parse --show-toplevel)/.claude/scripts/detect-agent-harness.sh"
}

@test "AGENT_HARNESS=claude → claude" {
    run env -u CLAUDECODE -u CLAUDE_CODE -u GROK_SESSION -u GROK_WORKFLOW_HOST \
        AGENT_HARNESS=claude "$BREW_BASH" "$SCRIPT" --print
    [ "$status" -eq 0 ]
    [ "$output" = "claude" ]
}

@test "AGENT_HARNESS=grok → grok" {
    run env -u CLAUDECODE -u CLAUDE_CODE AGENT_HARNESS=grok "$BREW_BASH" "$SCRIPT" --print
    [ "$status" -eq 0 ]
    [ "$output" = "grok" ]
}

@test "invalid AGENT_HARNESS fails closed" {
    run env AGENT_HARNESS=emacs "$BREW_BASH" "$SCRIPT" --print
    [ "$status" -eq 2 ]
}

@test "CLAUDECODE marker → claude" {
    run env -u AGENT_HARNESS -u GROK_SESSION CLAUDECODE=1 "$BREW_BASH" "$SCRIPT" --print
    [ "$status" -eq 0 ]
    [ "$output" = "claude" ]
}
