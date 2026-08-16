#!/usr/bin/env bash
# surface-executable-index.sh — Claude Code SessionStart best-effort surfacing hook.
#
# Loads the approved-first executable catalog (`.claude/scripts/INDEX.md`) into the
# session context so shared `.claude/scripts/*.sh` and `.claude/workflows/*.js` are
# visible before any script is authored — the demand side of Skill Discovery
# Optimization for executables (plan
# 2026-07-30-executable-discovery-optimization-index-and-surfacing, Phase 3 / D3).
#
# This is BEST-EFFORT (D3): the authoritative surfacing baseline is the CLAUDE.md
# pointer + prefer-approved rule, which always works. If the harness honours a
# SessionStart hook, this loads the index automatically the way MEMORY.md loads;
# if it does not, surfacing degrades to the pointer with no loss of correctness.
#
# The hook reads no meaningful stdin (SessionStart carries a small JSON payload it
# ignores) and emits the index as additionalContext on stdout via the SessionStart
# hookSpecificOutput schema. It never fails the session: a missing index or any
# error exits 0 with no output.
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

root="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel 2>/dev/null || true)}"
index="$root/.claude/scripts/INDEX.md"

# Missing index (e.g. a fresh clone before Phase 2) — surface nothing, never fail.
[ -n "$root" ] && [ -f "$index" ] || exit 0

body="$(cat "$index")"

# Emit the index as additionalContext. jq builds the JSON so the markdown body is
# escaped correctly; if jq is unavailable, exit 0 rather than emit malformed JSON.
command -v jq >/dev/null 2>&1 || exit 0

jq -n --arg ctx "$body" \
    '{hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: $ctx}}'
