#!/usr/bin/env bash
# session-context-growth-tools-lib.sh — sourceable helpers for session-context-growth.sh.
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
[[ -n "${_SESSION_CONTEXT_GROWTH_TOOLS_LIB_SOURCED:-}" ]] && return 0
_SESSION_CONTEXT_GROWTH_TOOLS_LIB_SOURCED=1
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "session-context-growth-tools-lib.sh" || {
    unset _SESSION_CONTEXT_GROWTH_TOOLS_LIB_SOURCED
    return 1
}

_tool_name_counts_rows() {
	local tool_stream="$1"
	local total="$2"
	# shellcheck disable=SC1010,SC2016
	printf '%s\n' "$tool_stream" |
		TOTAL="$total" mlr --nidx --fs $'\t' --ojsonl \
			label tool \
			then stats1 -a count -f tool -g tool \
			then rename tool_count,n \
			then put '$pct = int($n * 100 / int(ENV["TOTAL"]) + 0.5)' \
			then sort -rn -f n -f tool \
			2>/dev/null || true
}

_tool_name_counts() {
	echo ""
	echo "--- TOOL CALL COUNTS ---"
	if [[ -z "$_AT_TOOL_CALL_DATA" ]]; then
		echo "(none)"
		return
	fi
	local tool_stream total counts_rows
	tool_stream=$(printf '%s\n' "$_AT_TOOL_CALL_DATA" |
		awk -F'\t' 'NF > 0 && $1 != "" { print $1 }')
	total=$(printf '%s\n' "$tool_stream" | grep -c . 2>/dev/null || true)
	if [[ "$total" -eq 0 ]]; then
		echo "(none)"
		return
	fi
	printf "| %-24s | %5s | %3s |\n" "Tool" "Count" "%"
	printf "|%s|%s|%s|\n" "--------------------------" "-------" "-----"
	counts_rows=$(_tool_name_counts_rows "$tool_stream" "$total")
	if [[ -z "$counts_rows" ]]; then
		echo "(none)"
		return
	fi
	local row tool n pct
	while IFS= read -r row; do
		[[ -z "$row" ]] && continue
		tool=$(printf '%s' "$row" | jq -r '.tool' 2>/dev/null || true)
		n=$(printf '%s' "$row" | jq -r '.n' 2>/dev/null || true)
		pct=$(printf '%s' "$row" | jq -r '.pct' 2>/dev/null || true)
		[[ -z "$tool" || -z "$n" ]] && continue
		printf "| %-24s | %5d | %3d |\n" "$tool" "$n" "$pct"
	done <<<"$counts_rows"
	printf "\nTotal: %d tool calls\n" "$total"
}

_tool_histogram_collect_large() {
	_AT_LARGE_CALLS=()
	_AT_LARGE_COUNT=0
	local tool size lines has_flow has_shebang is_sh_write lbl
	while IFS=$'\t' read -r tool size lines has_flow has_shebang is_sh_write lbl; do
		[[ -z "$tool" ]] && continue
		if [[ $size -ge 2000 ]]; then
			_AT_LARGE_CALLS+=("$tool	$size	$lines	$has_flow	$has_shebang	$is_sh_write	$lbl")
			_AT_LARGE_COUNT=$((_AT_LARGE_COUNT + 1))
		fi
	done <<<"$_AT_TOOL_CALL_DATA"
}

_tool_histogram_pivot() {
	local mlr_pivot
	# shellcheck disable=SC1010,SC2016
	mlr_pivot=$(printf '%s\n' "$_AT_TOOL_CALL_DATA" |
		mlr --nidx --fs "\t" --ojsonl \
			label tool,size,lines,has_flow,has_shebang,is_sh_write,lbl \
			then put '$size = int($size);
				$bucket = ($size < 100)  ? "tiny"
				: (($size < 500)  ? "small"
				: (($size < 2000) ? "medium" : "large"))' \
			then stats1 -a count -f size -g tool,bucket \
			then rename size_count,n \
			then reshape -s bucket,n \
			then sort -f tool \
			2>/dev/null || true)
	printf '%s\n' "$mlr_pivot" |
		jq -r '[
			.tool,
			(.tiny   // 0 | tonumber),
			(.small  // 0 | tonumber),
			(.medium // 0 | tonumber),
			(.large  // 0 | tonumber)
		  ] | @tsv' 2>/dev/null || true
}

_tool_histogram() {
	if [[ -z "$_AT_TOOL_CALL_DATA" ]]; then
		echo ""
		echo "No tool calls found."
		echo ""
		_AT_LARGE_COUNT=-1
		return
	fi
	echo ""
	echo "--- TOOL CALL SIZE HISTOGRAM ---"
	_tool_histogram_collect_large
	printf "| %-22s | %6s | %9s | %8s | %6s |\n" \
		"Tool" "<100" "100-499" "500-1999" "2000+"
	printf "|%s|%s|%s|%s|%s|\n" \
		"------------------------" "--------" "-----------" "----------" "--------"
	local hist_rows tool tiny small medium large
	hist_rows=$(_tool_histogram_pivot)
	while IFS=$'\t' read -r tool tiny small medium large; do
		[[ -z "$tool" ]] && continue
		printf "| %-22s | %6d | %9d | %8d | %6d |\n" \
			"$tool" "$tiny" "$small" "$medium" "$large"
	done <<<"$hist_rows"
}
