#!/usr/bin/env bash
# score-args-lib.sh — CLI parse and corpus/item resolution for score.sh.
# Not an executable. Sourced by the driver; no set -e (caller owns errexit).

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
[[ -n "${_SCORE_ARGS_LIB_SOURCED:-}" ]] && return 0
_SCORE_ARGS_LIB_SOURCED=1

score_usage() {
	printf 'Usage: score.sh <skill> <candidate-path> [<N>] [--oracle-mode swift]\n' >&2
}

score_parse_oracle_mode() {
	local val="$1"
	if [[ "$val" != "swift" ]]; then
		printf 'score.sh: unknown --oracle-mode value: %s (only "swift" is supported)\n' "$val" >&2
		return 1
	fi
	ORACLE_MODE="swift"
}

score_parse_args() {
	if [[ $# -lt 2 ]]; then
		score_usage
		return 1
	fi
	SKILL=$1
	CANDIDATE_PATH=$2
	shift 2
	ROUND=""
	export ORACLE_MODE="deferred"
	while [[ $# -gt 0 ]]; do
		case "$1" in
		--oracle-mode)
			shift
			if [[ $# -eq 0 ]]; then
				printf 'score.sh: --oracle-mode requires an argument\n' >&2
				return 1
			fi
			score_parse_oracle_mode "$1" || return 1
			shift
			;;
		--oracle-mode=*)
			score_parse_oracle_mode "${1#--oracle-mode=}" || return 1
			shift
			;;
		[0-9]*)
			if [[ -z "$ROUND" ]]; then
				ROUND="$1"
			else
				printf 'score.sh: unexpected argument: %s\n' "$1" >&2
				return 1
			fi
			shift
			;;
		*)
			printf 'score.sh: unknown flag: %s\n' "$1" >&2
			return 1
			;;
		esac
	done
	[[ -n "$SKILL" ]] || {
		printf 'score.sh: skill must not be empty\n' >&2
		return 1
	}
	[[ -n "$CANDIDATE_PATH" ]] || {
		printf 'score.sh: candidate-path must not be empty\n' >&2
		return 1
	}
}

score_resolve_paths() {
	if [[ ! -f "$CANDIDATE_PATH" ]]; then
		printf 'score.sh: candidate-path not found: %s\n' "$CANDIDATE_PATH" >&2
		return 1
	fi
	CORPUS="${SCRIPT_DIR}/../corpus/$SKILL"
	if [[ ! -d "$CORPUS" ]]; then
		printf 'score.sh: corpus directory not found for skill %s: %s\n' "$SKILL" "$CORPUS" >&2
		return 1
	fi
	CANDIDATES_DIR="$CORPUS/candidates"
	if [[ -z "$ROUND" ]]; then
		local max_round=0 num d
		while IFS= read -r d; do
			num="${d##*-}"
			if [[ "$num" =~ ^[0-9]+$ ]] && [[ $num -gt $max_round ]]; then
				max_round=$num
			fi
		done < <(find "$CANDIDATES_DIR" -maxdepth 1 -name 'round-*' -type d 2>/dev/null || true)
		ROUND=$((max_round + 1))
	fi
	export ROUND_DIR="$CANDIDATES_DIR/round-$ROUND"
}

score_collect_items() {
	local item_count=0 _
	ITEMS_DIR="$CORPUS/heldout"
	if [[ -d "$ITEMS_DIR" ]]; then
		while IFS= read -r _; do
			item_count=$((item_count + 1))
		done < <(find "$ITEMS_DIR" -maxdepth 1 -mindepth 1 -type d 2>/dev/null || true)
	fi
	if [[ $item_count -eq 0 ]]; then
		ITEMS_DIR="$CORPUS/dev"
	fi
	if [[ ! -d "$ITEMS_DIR" ]]; then
		printf 'score.sh: no items directory found for skill %s\n' "$SKILL" >&2
		return 1
	fi
	item_dirs=()
	local d
	while IFS= read -r d; do
		item_dirs+=("$d")
	done < <(find "$ITEMS_DIR" -maxdepth 1 -mindepth 1 -type d | sort)
	if [[ ${#item_dirs[@]} -eq 0 ]]; then
		printf 'score.sh: no items found in %s\n' "$ITEMS_DIR" >&2
		return 1
	fi
}
