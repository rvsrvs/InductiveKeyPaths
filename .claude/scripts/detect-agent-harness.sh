#!/usr/bin/env bash
# when: a skill or script must dual-dispatch a named workflow to Claude JS vs Grok Rhai
#   (plan-review, plan-implement, skill-review, wiki-audit) without guessing the host.
# usage: detect-agent-harness.sh [--print claude|grok]
#   Exit 0 and print HARNESS=claude|grok. With --print, print only the token.
# portability: any
# approved: yes
#
# Deterministic rule (plan 2026-07-31-claude-workflow-uplift-to-grok-workflows D2):
#   1. Explicit override: AGENT_HARNESS=claude|grok (or CLAUDE_CODE_ENTRYPOINT set → claude)
#   2. Else if GROK_WORKFLOW_HOST=1 or Grok-specific env seen → grok
#   3. Else if running under Claude Code (CLAUDECODE / CLAUDE_CODE / anthropic path hints) → claude
#   4. Else if this is the Grok Build TUI (GROK_SESSION / xAI path) → grok
#   5. Else default: if .grok/rules exists in repo and no Claude marker → grok when
#      only .grok is distinctive; prefer claude if CLAUDE.md tooling assumes Claude.
#   Fail-closed: unknown → exit 2 with message (do not invent a host).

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

print_only=0
if [[ "${1:-}" == "--print" ]]; then
	print_only=1
fi

REPO="$(git rev-parse --show-toplevel 2>/dev/null || true)"

detect() {
	local override="${AGENT_HARNESS:-}"
	if [[ -n "$override" ]]; then
		case "$override" in
		claude | grok)
			echo "$override"
			return 0
			;;
		*)
			echo "Error: AGENT_HARNESS must be claude or grok (got '$override')" >&2
			return 2
			;;
		esac
	fi

	# Explicit Grok markers
	if [[ "${GROK_WORKFLOW_HOST:-}" == "1" || -n "${GROK_SESSION:-}" || -n "${XAI_GROK_TUI:-}" ]]; then
		echo "grok"
		return 0
	fi

	# Claude Code markers (common in Claude sessions)
	if [[ -n "${CLAUDECODE:-}" || -n "${CLAUDE_CODE:-}" || -n "${CLAUDE_CODE_ENTRYPOINT:-}" ]]; then
		echo "claude"
		return 0
	fi

	# Heuristic: Grok Build often has no CLAUDE_* env; prefer grok when only
	# project .grok/rules is present and user is in a grok session shell with
	# GROK in TERM_PROGRAM or similar.
	if [[ -n "${TERM_PROGRAM:-}" && "${TERM_PROGRAM}" == *Grok* ]]; then
		echo "grok"
		return 0
	fi

	# Project with .grok/rules and no Claude markers → assume Grok Build session.
	if [[ -n "$REPO" && -d "$REPO/.grok/rules" ]]; then
		echo "grok"
		return 0
	fi

	echo "Error: cannot detect agent harness. Set AGENT_HARNESS=claude|grok explicitly." >&2
	return 2
}

h="$(detect)" || exit $?
if [[ "$print_only" -eq 1 ]]; then
	printf '%s\n' "$h"
else
	printf 'HARNESS=%s\n' "$h"
fi
exit 0
