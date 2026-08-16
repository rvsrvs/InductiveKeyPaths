#!/usr/bin/env bash
# when: session-audit Step 0 — analyse a Claude session transcript and emit 9 signal
#   sections: session-duration (wall-clock span), session-header (turn/token overview),
#   context-growth-table (per-turn token growth), context-growth-summary (peak/final
#   stats), tool-name-counts (call-frequency table), tool-histogram (large-call
#   breakdown), scriptability-scoring (inline-script extraction candidates),
#   blast-radius (file-access breadth), repeated-calls (duplicate-call detection),
#   and subagent-summary (cross-sidechain agent-population overview).
#   Detects sessions where context ballooned, permissions were elevated, or long inline
#   scripts should be extracted.
#   With --sidechains: also analyse Agent-tool sidechain populations, grouped by
#   contiguous blocks, so subagent context growth is visible alongside the main chain.
#   With --since-minutes N: discover workflow-spawned JSONL files in the same project
#   dir modified within the last N minutes and run the analysis on each.
#   With --session-id <uuid>: resolve a specific session by UUID from Claude project dirs.
#   With --most-recent: select the next-newest session, skipping the current session.
#   With --list: list available sessions newest-first (UUID-prefix, mtime, title).
# usage: session-context-growth.sh [--threshold <tokens>] [--transcript <path>]
#   [--session-id <uuid>] [--most-recent] [--list [--project <slug>]]
#   [--sidechains] [--since-minutes <N>]
#   --threshold <n>     flag turns whose total context exceeds n tokens (default: 100000)
#   --transcript <p>    use this .jsonl file instead of auto-detecting the current session
#   --session-id <uuid> resolve <uuid>.jsonl from Claude project dirs and use as transcript
#   --most-recent       select the next-newest session, skipping the current session
#   --list              list available sessions newest-first (UUID-prefix, mtime, title)
#   --project <slug>    (with --list) override auto-detected project slug
#   --sidechains        also analyse each contiguous sidechain block found in the transcript
#   --since-minutes <N> discover and analyse all .jsonl files in the same project dir
#                       whose mtime is within the last N minutes (excludes the main file)
# portability: any
# approved: yes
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

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source-path=SCRIPTDIR source=lib/session-context-growth-resolve-lib.sh
source "$SCRIPT_DIR/lib/session-context-growth-resolve-lib.sh"
# shellcheck source-path=SCRIPTDIR source=lib/session-context-growth-signals-lib.sh
source "$SCRIPT_DIR/lib/session-context-growth-signals-lib.sh"
# shellcheck source-path=SCRIPTDIR source=lib/session-context-growth-tools-lib.sh
source "$SCRIPT_DIR/lib/session-context-growth-tools-lib.sh"
# shellcheck source-path=SCRIPTDIR source=lib/session-context-growth-access-lib.sh
source "$SCRIPT_DIR/lib/session-context-growth-access-lib.sh"
# shellcheck source-path=SCRIPTDIR source=lib/session-context-growth-subagent-lib.sh
source "$SCRIPT_DIR/lib/session-context-growth-subagent-lib.sh"
# shellcheck source-path=SCRIPTDIR source=lib/session-context-growth-run-lib.sh
source "$SCRIPT_DIR/lib/session-context-growth-run-lib.sh"

# Driver-owned globals consumed by sourced helpers (export for SC2034).
export THRESHOLD=100000
EXPLICIT_TRANSCRIPT=""
SESSION_ID=""
MOST_RECENT=false
LIST_MODE=false
export LIST_PROJECT=""
export SHOW_SIDECHAINS=false
export SINCE_MINUTES=""

while [[ $# -gt 0 ]]; do
	case "$1" in
	--threshold)
		THRESHOLD="$2"
		shift 2
		;;
	--transcript)
		EXPLICIT_TRANSCRIPT="$2"
		shift 2
		;;
	--session-id)
		SESSION_ID="$2"
		shift 2
		;;
	--most-recent)
		MOST_RECENT=true
		shift
		;;
	--list)
		LIST_MODE=true
		shift
		;;
	--project)
		LIST_PROJECT="$2"
		shift 2
		;;
	--sidechains)
		SHOW_SIDECHAINS=true
		shift
		;;
	--since-minutes)
		SINCE_MINUTES="$2"
		shift 2
		;;
	*)
		echo "Unknown option: $1" >&2
		exit 1
		;;
	esac
done

_count_sel=0
[[ -n "$EXPLICIT_TRANSCRIPT" ]] && _count_sel=$((_count_sel + 1))
[[ -n "$SESSION_ID" ]] && _count_sel=$((_count_sel + 1))
[[ "$MOST_RECENT" == "true" ]] && _count_sel=$((_count_sel + 1))
if [[ $_count_sel -gt 1 ]]; then
	echo "ERROR: --transcript, --session-id, and --most-recent are mutually exclusive." >&2
	echo "  Provided flags:" >&2
	[[ -n "$EXPLICIT_TRANSCRIPT" ]] && echo "    --transcript '$EXPLICIT_TRANSCRIPT'" >&2
	[[ -n "$SESSION_ID" ]] && echo "    --session-id '$SESSION_ID'" >&2
	[[ "$MOST_RECENT" == "true" ]] && echo "    --most-recent" >&2
	exit 1
fi
unset _count_sel

export CLI_BASE="$HOME/.claude/projects"
export XCODE_BASE="$HOME/Library/Developer/Xcode/CodingAssistant/ClaudeAgentConfig/projects"
_check_deps

if [[ "$LIST_MODE" == "true" ]]; then
	_cmd_list_sessions || exit 1
	exit 0
fi

_resolve_transcript || exit 1
if [[ -z "${TRANSCRIPT:-}" || ! -f "$TRANSCRIPT" ]]; then
	echo "ERROR: no session transcript found under ~/.claude/projects or Xcode CodingAssistant dir" >&2
	exit 1
fi

_AT_TURN_DATA=""
_AT_HUMAN_TURNS=0
_AT_TOOL_CALL_DATA=""
_AT_TURN=0
_AT_PEAK_TOTAL=0
_AT_FINAL_TOTAL=0
_AT_ABOVE_THRESHOLD=0
_AT_LARGE_COUNT=-1
_AT_LARGE_CALLS=()

_run_session_analysis "$TRANSCRIPT"
