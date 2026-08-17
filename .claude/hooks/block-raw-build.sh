#!/usr/bin/env bash
# block-raw-build.sh — Claude Code PreToolUse(Bash) guardrail.
#
# Denies raw command-line builds/tests (`xcodebuild`, `swift build`, `swift test`)
# and redirects to the Xcode MCP tools (`BuildProject` / `RunAllTests`), which are
# the project's canonical, allow-listed build path. Reads the hook payload on
# stdin and, on a match, emits a PreToolUse "deny" decision on stdout; otherwise
# exits 0 (no opinion — the normal permission flow proceeds).
#
# Snapshot re-recording needs no exception: it runs through the MCP RunAllTests
# tool (the suite records missing snapshots by default; MACRO_TESTING_RECORD
# forces full/never modes) — never a raw `xcodebuild`. See 10-Recording.md §10.5.
#
# OPT-IN, per project (B14). "Use the Xcode MCP tools instead" is true of a project whose
# canonical build path IS the Xcode MCP — it is false of a Swift package, of a Tuist project
# nobody has opened in Xcode, and of every project `cc-harness new` scaffolds, where the only
# way to build anything is the command line this hook denies. A user-scope pack that denied
# it everywhere would mean every new project needed manual repair before its first build,
# which is exactly the wrong pack boundary B14 exists to catch. So the guard is inert unless
# the project asks for it, by having .claude/build-via-xcode-mcp.
# Re-exec under bash 5+ if PATH resolved an older bash (hooks/MCP can carry a stripped PATH).
if ((BASH_VERSINFO[0] < 5)); then
    # shellcheck disable=SC2016  # ${BASH_VERSINFO[0]} expands in the probed shell, not here.
    for _b in $(command -v -a bash 2>/dev/null) /opt/homebrew/bin/bash /usr/local/bin/bash; do
        [ -x "$_b" ] || continue
        _v=$("$_b" -c 'echo ${BASH_VERSINFO[0]}' 2>/dev/null) || continue
        [ "${_v:-0}" -ge 5 ] && exec "$_b" "$0" "$@"
    done
    echo "requires bash 5+ (found $BASH_VERSION; none on PATH or either Homebrew prefix)" >&2
    exit 78
fi
set -euo pipefail

input="$(cat)"

# The opt-in marker. CLAUDE_PROJECT_DIR is what Claude Code exports; the payload's `cwd` is
# the fallback for a runtime that does not. No marker → no opinion, and the build runs.
project_dir="${CLAUDE_PROJECT_DIR:-$(printf '%s' "$input" | jq -r '.cwd // ""')}"
[[ -n "$project_dir" && -f "$project_dir/.claude/build-via-xcode-mcp" ]] || exit 0

# Extract the Bash command; empty for non-Bash tools (then we have no opinion).
cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // ""')"
[[ -z "$cmd" ]] && exit 0

# Match a raw build/test CLI invoked as a command (start of line or after a
# shell separator), not merely mentioned as a substring of some path. The
# boundary classes include shell metacharacters (`;`, `&`, `|`, parens, backtick)
# so command-substitution and grouping forms like $(xcodebuild) are caught too.
# shellcheck disable=SC2016  # backticks here are literal regex chars — the single
# quotes are intentional; no shell expansion is wanted.
raw_re='(^|[;&|(`]|[[:space:]])(xcodebuild|swift[[:space:]]+(build|test))([[:space:]]|[;&|)`]|$)'

# One exemption: the WorkflowSpec package (.claude/WorkflowSpec — the workflow spec front end and
# the two emitters, HarnessRefactoring Rec J). It is a separate SwiftPM package that is not in any
# Xcode project, so BuildProject / RunAllTests cannot reach it and there is no canonical path to
# redirect to. The exemption is keyed on an explicit --package-path naming that package, so it
# cannot be used to build the main package by accident.
exempt_re='--package-path[[:space:]=]+[^[:space:]]*WorkflowSpec'
# `--` before the pattern: it starts with two dashes, which grep would otherwise read as options.
if printf '%s' "$cmd" | grep -Eq -- "$exempt_re"; then
    exit 0
fi

if printf '%s' "$cmd" | grep -Eq "$raw_re"; then
    reason='Raw command-line builds/tests are blocked in this project. Use the Xcode MCP tools instead: BuildProject to build, RunAllTests to run tests (see CLAUDE.md → Tools). Snapshot re-recording also runs through RunAllTests (MACRO_TESTING_RECORD controls the mode) — see 10-Recording.md §10.5.'
    jq -cn --arg r "$reason" \
        '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
    exit 0
fi

exit 0
