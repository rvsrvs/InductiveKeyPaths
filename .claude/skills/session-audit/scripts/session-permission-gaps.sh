#!/usr/bin/env bash
# when: session-audit Step 1 — list Bash commands and MCP tool calls from the current session
#   transcript, frequency-sorted, alongside the settings.json allowlist, so the audit agent
#   can identify un-allowlisted patterns as SCRIPT_CANDIDATE or ALLOWLIST_CANDIDATE.
#   Auto-detects session transcript via --most-recent or --session-id when --transcript
#   is not supplied.
# usage: session-permission-gaps.sh [--transcript <path>] [--most-recent]
#   [--session-id <uuid>]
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

EXPLICIT_TRANSCRIPT=""
SESSION_ID=""
MOST_RECENT=false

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
	-h | --help)
		echo "Usage: session-permission-gaps.sh [--transcript <path>] [--most-recent]" >&2
		echo "  [--session-id <uuid>]" >&2
		exit 0
		;;
	*)
		echo "Error: unknown argument: $1" >&2
		echo "Usage: session-permission-gaps.sh [--transcript <path>] [--most-recent]" >&2
		echo "  [--session-id <uuid>]" >&2
		exit 1
		;;
	esac
done

# ── Mutual exclusivity check ──────────────────────────────────────────────────
_count_sel=0
[[ -n "$EXPLICIT_TRANSCRIPT" ]] && _count_sel=$((_count_sel + 1))
[[ -n "$SESSION_ID" ]] && _count_sel=$((_count_sel + 1))
[[ "$MOST_RECENT" == "true" ]] && _count_sel=$((_count_sel + 1))
if [[ $_count_sel -gt 1 ]]; then
	echo "ERROR: --transcript, --session-id, and --most-recent are mutually exclusive." >&2
	exit 1
fi
unset _count_sel

if ! command -v jq >/dev/null 2>&1; then
	echo "ERROR: jq required (brew install jq)" >&2
	exit 1
fi

# ── Project directory constants ───────────────────────────────────────────────
CLI_BASE="$HOME/.claude/projects"
XCODE_BASE="$HOME/Library/Developer/Xcode/CodingAssistant/ClaudeAgentConfig/projects"

# ── Helper functions (inlined from session-interrupt-audit.sh) ────────────────

# _newest_jsonl <dir>: most recently modified .jsonl in <dir>, or empty
_newest_jsonl() {
	local f
	f=$(find "$1" -maxdepth 1 -name "*.jsonl" -print0 2>/dev/null |
		xargs -0 ls -1t 2>/dev/null | head -1)
	echo "$f"
}

_slug() {
	local p="$1"
	p="${p//\//-}"
	p="${p//./-}"
	echo "$p"
}

# _find_project_dir: find the project directory for the current repo
# Outputs the dir path, or empty string if not found
_find_project_dir() {
	local main_repo current_repo slug base dir t
	main_repo=$(git worktree list --porcelain 2>/dev/null | awk '/^worktree /{print $2; exit}')
	current_repo=$(git rev-parse --show-toplevel)
	for candidate_path in "$current_repo" "$main_repo"; do
		[[ -z "$candidate_path" ]] && continue
		slug=$(_slug "$candidate_path")
		for base in "$XCODE_BASE" "$CLI_BASE"; do
			[[ -d "$base" ]] || continue
			while IFS= read -r -d '' dir; do
				t=$(_newest_jsonl "$dir")
				if [[ -n "$t" ]]; then
					dirname "$t"
					return 0
				fi
			done < <(find "$base" -maxdepth 1 -type d \
				\( -name "$slug" -o -name "${slug}--*" \) -print0 2>/dev/null)
		done
	done
	# Fallback: directory containing the most recently modified file across all bases
	for base in "$XCODE_BASE" "$CLI_BASE"; do
		[[ -d "$base" ]] || continue
		t=$(find "$base" -maxdepth 2 -name "*.jsonl" -print0 2>/dev/null |
			xargs -0 ls -1t 2>/dev/null | head -1)
		if [[ -n "$t" ]]; then
			dirname "$t"
			return 0
		fi
	done
	echo ""
}

# _resolve_session_id <uuid>: find <uuid>.jsonl in Xcode then CLI project dirs
_resolve_session_id() {
	local uuid="$1"
	local match
	match=$(find "$XCODE_BASE" "$CLI_BASE" -maxdepth 2 -name "${uuid}.jsonl" 2>/dev/null | head -1)
	echo "$match"
}

# _resolve_most_recent: return the next-newest .jsonl excluding the current session
# Args: <project_dir> <current_file>
_resolve_most_recent() {
	local dir="$1" current="$2"
	# Return the newest .jsonl in dir that is not current (mtime order, newest first)
	find "$dir" -maxdepth 1 -name "*.jsonl" -print0 2>/dev/null |
		xargs -0 ls -1t 2>/dev/null |
		grep -Fv "$current" |
		head -1 || true
}

# ── Locate transcript ─────────────────────────────────────────────────────────
if [[ -n "$EXPLICIT_TRANSCRIPT" ]]; then
	TRANSCRIPT="$EXPLICIT_TRANSCRIPT"
elif [[ -n "$SESSION_ID" ]]; then
	TRANSCRIPT=$(_resolve_session_id "$SESSION_ID")
	if [[ -z "$TRANSCRIPT" ]]; then
		echo "ERROR: session '$SESSION_ID' not found under:" >&2
		echo "  Xcode: $XCODE_BASE" >&2
		echo "  CLI:   $CLI_BASE" >&2
		exit 1
	fi
elif [[ "$MOST_RECENT" == "true" ]]; then
	_proj_dir=$(_find_project_dir)
	if [[ -z "$_proj_dir" ]]; then
		echo "ERROR: no project directory found for --most-recent" >&2
		exit 1
	fi
	_current=$(_newest_jsonl "$_proj_dir")
	if [[ -z "$_current" ]]; then
		echo "ERROR: no session files found in '$_proj_dir'" >&2
		exit 1
	fi
	TRANSCRIPT=$(_resolve_most_recent "$_proj_dir" "$_current")
	if [[ -z "$TRANSCRIPT" ]]; then
		echo "ERROR: no prior session found — only one session file exists for this project" >&2
		exit 1
	fi
	unset _proj_dir _current
else
	# Auto-detect: main repo path → slug → project dir → newest .jsonl
	_main_repo=$(git worktree list --porcelain 2>/dev/null | awk '/^worktree /{print $2; exit}')
	_current_repo=$(git rev-parse --show-toplevel)

	TRANSCRIPT=""
	for _candidate_path in "$_current_repo" "$_main_repo"; do
		[[ -z "$_candidate_path" ]] && continue
		_slug=$(_slug "$_candidate_path")
		for _base in "$XCODE_BASE" "$CLI_BASE"; do
			[[ -d "$_base" ]] || continue
			while IFS= read -r -d '' _dir; do
				_t=$(_newest_jsonl "$_dir")
				if [[ -n "$_t" ]]; then
					TRANSCRIPT="$_t"
					break 3
				fi
			done < <(find "$_base" -maxdepth 1 -type d \
				\( -name "$_slug" -o -name "${_slug}--*" \) -print0 2>/dev/null)
		done
	done

	# Fallback: most-recently-modified across all project dirs
	if [[ -z "$TRANSCRIPT" ]]; then
		for _base in "$XCODE_BASE" "$CLI_BASE"; do
			[[ -d "$_base" ]] || continue
			_t=$(find "$_base" -maxdepth 2 -name "*.jsonl" -print0 2>/dev/null |
				xargs -0 ls -1t 2>/dev/null | head -1)
			if [[ -n "$_t" ]]; then
				TRANSCRIPT="$_t"
				break
			fi
		done
	fi
	unset _main_repo _current_repo _candidate_path _slug _base _dir _t
fi

if [[ -z "$TRANSCRIPT" || ! -f "$TRANSCRIPT" ]]; then
	echo "ERROR: no session transcript found under ~/.claude/projects or Xcode CodingAssistant dir" >&2
	exit 1
fi

REPO=$(git rev-parse --show-toplevel)
SETTINGS="$REPO/.claude/settings.json"

echo "=== PERMISSION GAPS ==="
echo "--- Allowlist (settings.json) ---"
jq -r '(.permissions.allow // []) | .[]' "$SETTINGS" 2>/dev/null ||
	echo "(none — settings.json not found)"
echo ""
echo "--- Bash commands this session (frequency sorted, first line only) ---"
jq -r '
  select(.message? != null and .message.role? == "assistant") |
  .message.content[]? |
  select(.type? == "tool_use" and .name? == "Bash") |
  (.input.command // "") | split("\n")[0] | ltrimstr(" ")
' "$TRANSCRIPT" 2>/dev/null | sort | uniq -c | sort -rn | head -50
echo ""
echo "--- MCP tool calls this session (frequency sorted) ---"
jq -r '
  select(.message? != null and .message.role? == "assistant") |
  .message.content[]? |
  select(.type? == "tool_use" and (.name? | startswith("mcp__"))) |
  .name
' "$TRANSCRIPT" 2>/dev/null | sort | uniq -c | sort -rn | head -20
echo "=== END PERMISSION GAPS ==="
