#!/usr/bin/env bash
# session-interrupt-audit-resolve-lib.sh — transcript location helpers.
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
[[ -n "${_SESSION_INTERRUPT_AUDIT_RESOLVE_LIB_SOURCED:-}" ]] && return 0
_SESSION_INTERRUPT_AUDIT_RESOLVE_LIB_SOURCED=1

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

_resolve_session_id() {
	local uuid="$1"
	local match
	match=$(find "$XCODE_BASE" "$CLI_BASE" -maxdepth 2 -name "${uuid}.jsonl" 2>/dev/null | head -1)
	echo "$match"
}

_resolve_most_recent() {
	local dir="$1" current="$2"
	find "$dir" -maxdepth 1 -name "*.jsonl" -print0 2>/dev/null |
		xargs -0 ls -1t 2>/dev/null |
		grep -Fv "$current" |
		head -1 || true
}

sia_autodetect_transcript() {
	local main_repo current_repo candidate_path slug base dir t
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
					printf '%s\n' "$t"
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
			printf '%s\n' "$t"
			return 0
		fi
	done
}

sia_resolve_transcript() {
	local proj_dir current
	if [[ -n "$EXPLICIT_TRANSCRIPT" ]]; then
		TRANSCRIPT="$EXPLICIT_TRANSCRIPT"
	elif [[ -n "$SESSION_ID" ]]; then
		TRANSCRIPT=$(_resolve_session_id "$SESSION_ID")
		if [[ -z "$TRANSCRIPT" ]]; then
			echo "ERROR: session '$SESSION_ID' not found under:" >&2
			echo "  Xcode: $XCODE_BASE" >&2
			echo "  CLI:   $CLI_BASE" >&2
			return 1
		fi
	elif [[ "$MOST_RECENT" == "true" ]]; then
		proj_dir=$(_find_project_dir)
		if [[ -z "$proj_dir" ]]; then
			echo "ERROR: no project directory found for --most-recent" >&2
			return 1
		fi
		current=$(_newest_jsonl "$proj_dir")
		if [[ -z "$current" ]]; then
			echo "ERROR: no session files found in '$proj_dir'" >&2
			return 1
		fi
		TRANSCRIPT=$(_resolve_most_recent "$proj_dir" "$current")
		if [[ -z "$TRANSCRIPT" ]]; then
			echo "ERROR: no prior session found — only one session file exists for this project" >&2
			return 1
		fi
	else
		TRANSCRIPT="$(sia_autodetect_transcript || true)"
	fi
	if [[ -z "$TRANSCRIPT" || ! -f "$TRANSCRIPT" ]]; then
		echo "ERROR: no session transcript found under ~/.claude/projects or Xcode CodingAssistant dir" >&2
		return 1
	fi
}
