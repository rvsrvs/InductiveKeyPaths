#!/usr/bin/env bash
# session-context-growth-resolve-lib.sh — sourceable helpers for session-context-growth.sh.
# Not an executable. Sourced by the driver; no set -e (caller owns errexit).
# Do not clobber SCRIPT_DIR.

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
[[ -n "${_SESSION_CONTEXT_GROWTH_RESOLVE_LIB_SOURCED:-}" ]] && return 0
_SESSION_CONTEXT_GROWTH_RESOLVE_LIB_SOURCED=1
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "session-context-growth-resolve-lib.sh" || {
    unset _SESSION_CONTEXT_GROWTH_RESOLVE_LIB_SOURCED
    return 1
}

_check_deps() {
	local missing=()
	command -v jq &>/dev/null || missing+=("jq (brew install jq)")
	command -v mlr &>/dev/null || missing+=("mlr (brew install miller)")
	command -v datamash &>/dev/null || missing+=("datamash (brew install datamash)")
	if [[ ${#missing[@]} -gt 0 ]]; then
		printf 'ERROR: missing required tools:\n' >&2
		printf '  %s\n' "${missing[@]}" >&2
		exit 1
	fi
	local mlr_major
	mlr_major=$(mlr --version 2>&1 | grep -oE '[0-9]+' | head -1)
	if [[ "$mlr_major" -lt 6 ]]; then
		echo "WARN: mlr version $mlr_major detected; mlr 6+ recommended" >&2
	fi
}
_check_deps

_slug() {
	local p="$1"
	p="${p//\//-}"
	p="${p//./-}"
	echo "$p"
}

# _newest_jsonl <dir>: most recently modified .jsonl in <dir>, or empty
_newest_jsonl() {
	local f
	f=$(find "$1" -maxdepth 1 -name "*.jsonl" -print0 2>/dev/null |
		xargs -0 ls -1t 2>/dev/null | head -1)
	echo "$f"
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

# _list_sessions: list sessions in the project dir newest-first
# Args: <project_dir>
_list_sessions() {
	local dir="$1"
	# Collect files sorted newest-first using ls -1t
	local files_raw
	files_raw=$(find "$dir" -maxdepth 1 -name "*.jsonl" -print0 2>/dev/null |
		xargs -0 ls -1t 2>/dev/null || true)
	[[ -z "$files_raw" ]] && {
		echo "(no session files found in $dir)"
		return
	}

	while IFS= read -r f; do
		[[ -z "$f" ]] && continue
		local uuid
		uuid=$(basename "$f" .jsonl)
		local uuid_prefix="${uuid:0:8}"
		# mtime in ISO 8601 (macOS stat)
		local mtime
		mtime=$(stat -f '%Sm' -t '%Y-%m-%dT%H:%MZ' "$f" 2>/dev/null || echo "(unknown)")
		# Check for sibling directory (marks sessions that spawned workflow agents)
		local spawned=""
		if [[ -d "$(dirname "$f")/$uuid" ]]; then
			spawned="[spawned]"
		fi
		# Extract ai-title from the JSONL file
		local ai_title
		ai_title=$(jq -r 'select(.type == "ai-title") | .aiTitle // "(untitled)"' "$f" 2>/dev/null | head -1)
		[[ -z "$ai_title" ]] && ai_title="(untitled)"
		# Emit one line per session
		if [[ -n "$spawned" ]]; then
			printf '%s  %s  %-9s %s\n' "$uuid_prefix" "$mtime" "$spawned" "$ai_title"
		else
			printf '%s  %s  %s\n' "$uuid_prefix" "$mtime" "$ai_title"
		fi
	done <<<"$files_raw"
}

_list_resolve_project_dir() {
	local project_dir=""
	if [[ -n "${LIST_PROJECT:-}" ]]; then
		local base d
		for base in "$XCODE_BASE" "$CLI_BASE"; do
			[[ -d "$base" ]] || continue
			while IFS= read -r -d '' d; do
				project_dir="$d"
				break
			done < <(find "$base" -maxdepth 1 -type d \
				\( -name "$LIST_PROJECT" -o -name "${LIST_PROJECT}--*" \) -print0 2>/dev/null)
			[[ -n "$project_dir" ]] && break
		done
		if [[ -z "$project_dir" ]]; then
			echo "ERROR: no project directory found for slug '$LIST_PROJECT'" >&2
			return 1
		fi
	else
		project_dir=$(_find_project_dir)
		if [[ -z "$project_dir" ]]; then
			echo "ERROR: no project directory found; use --project <slug> to specify" >&2
			return 1
		fi
	fi
	printf '%s' "$project_dir"
}

_cmd_list_sessions() {
	local project_dir
	project_dir=$(_list_resolve_project_dir) || return 1
	echo "Sessions in: $project_dir"
	echo ""
	_list_sessions "$project_dir"
}

_resolve_transcript_explicit() {
	if [[ -n "${EXPLICIT_TRANSCRIPT:-}" ]]; then
		TRANSCRIPT="$EXPLICIT_TRANSCRIPT"
		return 0
	fi
	if [[ -n "${SESSION_ID:-}" ]]; then
		TRANSCRIPT=$(_resolve_session_id "$SESSION_ID")
		if [[ -z "$TRANSCRIPT" ]]; then
			echo "ERROR: session '$SESSION_ID' not found under:" >&2
			echo "  Xcode: $XCODE_BASE" >&2
			echo "  CLI:   $CLI_BASE" >&2
			return 1
		fi
		return 0
	fi
	return 1
}

_resolve_transcript_most_recent() {
	local _proj_dir _current
	_proj_dir=$(_find_project_dir)
	if [[ -z "$_proj_dir" ]]; then
		echo "ERROR: no project directory found for --most-recent" >&2
		return 1
	fi
	_current=$(_newest_jsonl "$_proj_dir")
	if [[ -z "$_current" ]]; then
		echo "ERROR: no session files found in '$_proj_dir'" >&2
		return 1
	fi
	TRANSCRIPT=$(_resolve_most_recent "$_proj_dir" "$_current")
	if [[ -z "$TRANSCRIPT" ]]; then
		echo "ERROR: no prior session found — only one session file exists for this project" >&2
		return 1
	fi
}

_resolve_transcript_autodetect() {
	local MAIN_REPO CURRENT_REPO slug base dir t
	MAIN_REPO=$(git worktree list --porcelain 2>/dev/null | awk '/^worktree /{print $2; exit}')
	CURRENT_REPO=$(git rev-parse --show-toplevel)
	TRANSCRIPT=""
	for candidate_path in "$CURRENT_REPO" "$MAIN_REPO"; do
		[[ -z "$candidate_path" ]] && continue
		slug=$(_slug "$candidate_path")
		for base in "$XCODE_BASE" "$CLI_BASE"; do
			[[ -d "$base" ]] || continue
			while IFS= read -r -d '' dir; do
				t=$(_newest_jsonl "$dir")
				if [[ -n "$t" ]]; then
					TRANSCRIPT="$t"
					return 0
				fi
			done < <(find "$base" -maxdepth 1 -type d \
				\( -name "$slug" -o -name "${slug}--*" \) -print0 2>/dev/null)
		done
	done
	for base in "$XCODE_BASE" "$CLI_BASE"; do
		[[ -d "$base" ]] || continue
		t=$(find "$base" -maxdepth 2 -name "*.jsonl" -print0 2>/dev/null |
			xargs -0 ls -1t 2>/dev/null | head -1)
		if [[ -n "$t" ]]; then
			TRANSCRIPT="$t"
			return 0
		fi
	done
}

_resolve_transcript() {
	if [[ -n "${EXPLICIT_TRANSCRIPT:-}" || -n "${SESSION_ID:-}" ]]; then
		_resolve_transcript_explicit
		return
	fi
	if [[ "${MOST_RECENT:-false}" == "true" ]]; then
		_resolve_transcript_most_recent
		return
	fi
	_resolve_transcript_autodetect
}
