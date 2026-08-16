#!/usr/bin/env bash
# when: session-audit Gather — pair tool_use/tool_result by tool_use_id, compute
#   timestamp delta, classify each call as ALLOWLISTED/BYPASS/INTERRUPTED_APPROVED/
#   UNLISTED_FAST/INTERRUPTED_DENIED. Auto-detects session transcript via --most-recent
#   or --session-id when --transcript is not supplied.
# usage: session-interrupt-audit.sh [--transcript <path>] [--most-recent]
#   [--session-id <uuid>] [--threshold-ms <n>]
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
# shellcheck source-path=SCRIPTDIR source=lib/session-interrupt-audit-resolve-lib.sh
source "$SCRIPT_DIR/lib/session-interrupt-audit-resolve-lib.sh"
# shellcheck source-path=SCRIPTDIR source=lib/session-interrupt-audit-classify-lib.sh
source "$SCRIPT_DIR/lib/session-interrupt-audit-classify-lib.sh"

export THRESHOLD_MS=4000
export EXPLICIT_TRANSCRIPT=""
export SESSION_ID=""
export MOST_RECENT=false

while [[ $# -gt 0 ]]; do
	case "$1" in
	--transcript)
		EXPLICIT_TRANSCRIPT="${2:?--transcript requires a value}"
		shift 2
		;;
	--session-id)
		SESSION_ID="${2:?--session-id requires a value}"
		shift 2
		;;
	--most-recent)
		MOST_RECENT=true
		shift
		;;
	--threshold-ms)
		THRESHOLD_MS="${2:?--threshold-ms requires a value}"
		shift 2
		;;
	-h | --help)
		echo "Usage: session-interrupt-audit.sh [--transcript <path>] [--most-recent]" >&2
		echo "  [--session-id <uuid>] [--threshold-ms <n>]" >&2
		exit 0
		;;
	*)
		echo "Error: unknown argument: $1" >&2
		echo "Usage: session-interrupt-audit.sh [--transcript <path>] [--most-recent]" >&2
		echo "  [--session-id <uuid>] [--threshold-ms <n>]" >&2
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
	exit 1
fi
unset _count_sel

export CLI_BASE="$HOME/.claude/projects"
export XCODE_BASE="$HOME/Library/Developer/Xcode/CodingAssistant/ClaudeAgentConfig/projects"
export TRANSCRIPT=""

sia_resolve_transcript || exit 1

export WORK
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

sia_run_audit
