#!/usr/bin/env bash
# session-context-growth-access-lib.sh — sourceable helpers for session-context-growth.sh.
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
[[ -n "${_SESSION_CONTEXT_GROWTH_ACCESS_LIB_SOURCED:-}" ]] && return 0
_SESSION_CONTEXT_GROWTH_ACCESS_LIB_SOURCED=1
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "session-context-growth-access-lib.sh" || {
    unset _SESSION_CONTEXT_GROWTH_ACCESS_LIB_SOURCED
    return 1
}

_scriptability_scoring() {
	[[ $_AT_LARGE_COUNT -eq -1 ]] && return

	if [[ $_AT_LARGE_COUNT -gt 0 ]]; then
		echo ""
		echo "--- SCRIPTABILITY SCORING (calls >= 2000 chars) ---"
		printf "| %5s | %-22s | %5s | %5s | %-7s | %-7s | %s\n" \
			"Score" "Tool" "Size" "Lines" "Flow" "Shebang" "Label / Verdict"
		printf "|%s|%s|%s|%s|%s|%s|%s\n" \
			"-------" "------------------------" "-------" "-------" "---------" "---------" "-----"

		while IFS=$'\t' read -r tool size lines has_flow has_shebang is_sh_write lbl; do
			local score verdict
			score=$(_score "$size" "$lines" "$has_flow" "$has_shebang" "$is_sh_write")
			verdict=$(_verdict "$score" "$tool" "$is_sh_write")
			printf "| %5d | %-22s | %5d | %5d | %-7s | %-7s | %s\n" \
				"$score" "$tool" "$size" "$lines" "$has_flow" "$has_shebang" "$lbl"
			printf "|       |                        |       |       |         |         | → %s\n" "$verdict"
		done < <(printf '%s\n' "${_AT_LARGE_CALLS[@]}" | sort -t$'\t' -k2 -rn)
	fi

	echo ""
	unset _AT_LARGE_CALLS
}

_normalize_file_access() {
	local file="$1"
	local sc_filter="$2"
	# Single-quoted jq program; no shell expansion needed inside.
	# SC2016: single quotes suppress shell expansion intentionally.
	# shellcheck disable=SC2016
	jq -rc "
    select(
      ($sc_filter)
      and .message? != null
      and .message.role? == \"assistant\"
    ) |
    .message.content[]? |
    select(.type? == \"tool_use\" and (.name | test(\"^(Read|Write|Edit|Bash|Grep)$\"))) |
    . as \$e |
    {
      tool: \$e.name,
      path: (
        if (\$e.name | test(\"^(Read|Write|Edit)$\"))
        then (\$e.input.file_path // \"(unknown)\")
        else \"(unknown)\"
        end
      ),
      key: (
        if   \$e.name == \"Bash\"
        then ((\$e.input.command // \"\") | split(\"\n\")[0] | .[0:80])
        elif \$e.name == \"Grep\"
        then (\$e.input.pattern // \"(unknown)\")
        else (\$e.input.file_path // \"(unknown)\")
        end
      )
    }
  " "$file" 2>/dev/null || true
}

_score() {
	local size=$1 lines=$2 has_flow=$3 has_shebang=$4 is_sh_write=$5
	local s=0
	# size contribution
	if [[ $size -ge 10000 ]]; then
		s=$((s + 3))
	elif [[ $size -ge 5000 ]]; then
		s=$((s + 2))
	else s=$((s + 1)); fi
	# line count contribution
	if [[ $lines -ge 30 ]]; then
		s=$((s + 3))
	elif [[ $lines -ge 10 ]]; then
		s=$((s + 2))
	else s=$((s + 1)); fi
	# control flow keywords
	[[ "$has_flow" == "true" ]] && s=$((s + 2))
	# shebang present
	[[ "$has_shebang" == "true" ]] && s=$((s + 1))
	# Write to a .sh file (already a script body — highest signal)
	[[ "$is_sh_write" == "true" ]] && s=$((s + 1))
	echo "$s"
}

_verdict() {
	local score=$1 tool=$2 is_sh_write=$3
	if [[ "$is_sh_write" == "true" ]]; then
		echo "SCRIPT  (writing a .sh — already a script; ensure it's in .claude/scripts/ and approved)"
	elif [[ $score -ge 8 ]]; then
		echo "SCRIPT  (/script-extract recommended)"
	elif [[ $score -ge 5 ]]; then
		echo "REVIEW  (recurring use would justify /script-extract)"
	else
		echo "SKIP    (ad-hoc, not worth extracting)"
	fi
}

_blast_radius_norm() {
	local file="$1"
	local sc_filter="$2"
	# shellcheck disable=SC2016
	_normalize_file_access "$file" "$sc_filter" |
		jq -rc 'select(.tool | test("^(Read|Write|Edit)$"))' 2>/dev/null || true
}

_blast_radius_hot_rows() {
	local norm_stream="$1"
	# shellcheck disable=SC1010,SC2016
	printf '%s\n' "$norm_stream" |
		mlr --jsonl \
			stats1 -a count -f path -g tool,path \
			then rename path_count,n \
			then filter '$n >= 2' \
			then sort -rn -f n \
			2>/dev/null || true
}

_blast_radius() {
	local file="$1"
	local sc_filter="$2"
	echo ""
	echo "--- FILE BLAST RADIUS ---"
	local norm_stream distinct_count hot_rows
	norm_stream=$(_blast_radius_norm "$file" "$sc_filter")
	if [[ -z "$norm_stream" ]]; then
		echo "(none — no Read/Write/Edit calls found)"
		return
	fi
	# shellcheck disable=SC2016
	distinct_count=$(printf '%s\n' "$norm_stream" |
		mlr --jsonl uniq -g path |
		wc -l |
		tr -d ' ' || true)
	[[ -z "$distinct_count" ]] && distinct_count=0
	printf "Distinct files touched: %d\n" "$distinct_count"
	echo "Hot files (accessed 2+ times):"
	hot_rows=$(_blast_radius_hot_rows "$norm_stream")
	if [[ -z "$hot_rows" ]]; then
		echo "(none — no files accessed 2+ times)"
		return
	fi
	printf "| %-6s | %-46s | %5s |\n" "Tool" "Path" "Count"
	printf "|%s|%s|%s|\n" "--------" "------------------------------------------------" "-------"
	local row tool path_val n
	while IFS= read -r row; do
		[[ -z "$row" ]] && continue
		tool=$(printf '%s' "$row" | jq -r '.tool' 2>/dev/null || true)
		path_val=$(printf '%s' "$row" | jq -r '.path' 2>/dev/null || true)
		n=$(printf '%s' "$row" | jq -r '.n' 2>/dev/null || true)
		[[ -z "$tool" || -z "$n" ]] && continue
		printf "| %-6s | %-46s | %5d |\n" "$tool" "$path_val" "$n"
	done <<<"$hot_rows"
}

_repeated_calls_rows() {
	local norm_stream="$1"
	# shellcheck disable=SC1010,SC2016
	printf '%s\n' "$norm_stream" |
		mlr --jsonl \
			stats1 -a count -f key -g tool,key \
			then rename key_count,n \
			then filter '$n >= 3' \
			then sort -rn -f n \
			2>/dev/null || true
}

_repeated_calls() {
	local file="$1"
	local sc_filter="$2"
	echo ""
	echo "--- REPEATED IDENTICAL CALLS (>=3 times) ---"
	local norm_stream repeated_rows
	norm_stream=$(_normalize_file_access "$file" "$sc_filter" || true)
	if [[ -z "$norm_stream" ]]; then
		echo "(none — no calls repeated 3+ times)"
		return
	fi
	repeated_rows=$(_repeated_calls_rows "$norm_stream")
	if [[ -z "$repeated_rows" ]]; then
		echo "(none — no calls repeated 3+ times)"
		return
	fi
	printf "| %-6s | %-48s | %5s |\n" "Tool" "Key / Command" "Count"
	printf "|%s|%s|%s|\n" "--------" "--------------------------------------------------" "-------"
	local found=false row tool key_val n
	while IFS= read -r row; do
		[[ -z "$row" ]] && continue
		tool=$(printf '%s' "$row" | jq -r '.tool' 2>/dev/null || true)
		key_val=$(printf '%s' "$row" | jq -r '.key' 2>/dev/null || true)
		n=$(printf '%s' "$row" | jq -r '.n' 2>/dev/null || true)
		[[ -z "$tool" || -z "$n" ]] && continue
		printf "| %-6s | %-48s | %5d |\n" "$tool" "$key_val" "$n"
		found=true
	done <<<"$repeated_rows"
	if [[ "$found" != "true" ]]; then
		echo "(none — no calls repeated 3+ times)"
	fi
}
