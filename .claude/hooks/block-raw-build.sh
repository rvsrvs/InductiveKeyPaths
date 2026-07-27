#!/usr/bin/env bash
# block-raw-build.sh — Claude Code PreToolUse(Bash) guardrail.
#
# Denies raw command-line builds/tests (`xcodebuild`, `swift build`, `swift test`)
# and redirects to the Xcode MCP tools (`BuildProject` / `RunAllTests`), which are
# the project's canonical, allow-listed build path. Reads the hook payload on
# stdin and, on a match, emits a PreToolUse "deny" decision on stdout; otherwise
# exits 0 (no opinion — the normal permission flow proceeds).
#
# Exception: any command that invokes the snapshot rerecord script (`rerecord`)
# is allowed — that script legitimately shells out to the build toolchain.
set -euo pipefail

input="$(cat)"

# Extract the Bash command; empty for non-Bash tools (then we have no opinion).
cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // ""')"
[[ -z "$cmd" ]] && exit 0

# Whitelist: the snapshot rerecord script is the one sanctioned raw-build path.
if printf '%s' "$cmd" | grep -Eq 'rerecord'; then
    exit 0
fi

# Match a raw build/test CLI invoked as a command (start of line or after a
# shell separator), not merely mentioned as a substring of some path. The
# boundary classes include shell metacharacters (`;`, `&`, `|`, parens, backtick)
# so command-substitution and grouping forms like $(xcodebuild) are caught too.
# shellcheck disable=SC2016  # backticks here are literal regex chars — the single
# quotes are intentional; no shell expansion is wanted.
raw_re='(^|[;&|(`]|[[:space:]])(xcodebuild|swift[[:space:]]+(build|test))([[:space:]]|[;&|)`]|$)'
if printf '%s' "$cmd" | grep -Eq "$raw_re"; then
    reason='Raw command-line builds/tests are blocked in this project. Use the Xcode MCP tools instead: BuildProject to build, RunAllTests to run tests (see CLAUDE.md → Tools). The one exception is the snapshot rerecord script.'
    jq -cn --arg r "$reason" \
        '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
    exit 0
fi

exit 0
