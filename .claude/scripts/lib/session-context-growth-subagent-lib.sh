#!/usr/bin/env bash
# session-context-growth-subagent-lib.sh — sourceable helpers for session-context-growth.sh.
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
[[ -n "${_SESSION_CONTEXT_GROWTH_SUBAGENT_LIB_SOURCED:-}" ]] && return 0
_SESSION_CONTEXT_GROWTH_SUBAGENT_LIB_SOURCED=1
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "session-context-growth-subagent-lib.sh" || {
    unset _SESSION_CONTEXT_GROWTH_SUBAGENT_LIB_SOURCED
    return 1
}

_analyse_transcript() {
	local file="$1" sc_filter="$2" label="$3"
	echo "=== $label ==="
	_session_duration "$file" "$sc_filter"
	_session_header "$file" "$sc_filter" || {
		echo ""
		return
	}
	_context_growth_table
	_context_growth_summary
	_tool_name_counts "$file" "$sc_filter"
	_tool_histogram "$file" "$sc_filter"
	_scriptability_scoring "$file" "$sc_filter"
	_blast_radius "$file" "$sc_filter"
	_repeated_calls "$file" "$sc_filter"
	echo ""
}

_subagent_main_tokens() {
	local main_chain_total=0
	if [[ -n "${_AT_TURN_DATA:-}" ]]; then
		main_chain_total=$(printf '%s\n' "$_AT_TURN_DATA" |
			awk -F'\t' '{ t += $1 + $2 + $3 } END { print (t > 0 ? t : 0) }')
	fi
	printf '%s' "$main_chain_total"
}

_subagent_sidechain_raw() {
	local file="$1"
	# shellcheck disable=SC2016
	jq -r '
      select(
        .isSidechain? == true
        and .message? != null
        and .message.role? == "assistant"
        and .message.usage? != null
      ) |
      [
        (.uuid // ""),
        (.parentMessageUuid // .parentUuid // ""),
        ((.message.usage.input_tokens // 0)
          + (.message.usage.cache_creation_input_tokens // 0)
          + (.message.usage.cache_read_input_tokens // 0)),
        ([ .message.content[]? | select(.type? == "tool_use") ] | length)
      ] | @tsv
    ' "$file" 2>/dev/null || true
}

_subagent_group_blocks() {
	local sc_raw="$1"
	local sc_blocks_tsv=""
	local prev_uuid="" cur_block_tokens=0 cur_block_turns=0 cur_block_tool_calls=0
	local in_block=false uuid parent_uuid tokens tool_calls
	while IFS=$'\t' read -r uuid parent_uuid tokens tool_calls; do
		[[ -z "$uuid" ]] && continue
		if [[ "$in_block" == "false" ]]; then
			cur_block_tokens=$tokens
			cur_block_turns=1
			cur_block_tool_calls=$tool_calls
			in_block=true
		elif [[ "$parent_uuid" == "$prev_uuid" ]]; then
			cur_block_tokens=$((cur_block_tokens + tokens))
			cur_block_turns=$((cur_block_turns + 1))
			cur_block_tool_calls=$((cur_block_tool_calls + tool_calls))
		else
			sc_blocks_tsv="${sc_blocks_tsv}${cur_block_tokens}	${cur_block_turns}	${cur_block_tool_calls}"$'\n'
			cur_block_tokens=$tokens
			cur_block_turns=1
			cur_block_tool_calls=$tool_calls
		fi
		prev_uuid="$uuid"
	done <<<"$sc_raw"
	if [[ "$in_block" == "true" ]]; then
		sc_blocks_tsv="${sc_blocks_tsv}${cur_block_tokens}	${cur_block_turns}	${cur_block_tool_calls}"$'\n'
	fi
	printf '%s' "$sc_blocks_tsv"
}

_subagent_block_sums() {
	local sc_blocks_tsv="$1"
	printf '%s' "$sc_blocks_tsv" |
		datamash sum 1 sum 2 sum 3 2>/dev/null || true
}

_subagent_workflow_totals() {
	local file="$1"
	local wf_total_tokens=0
	local wf_files_rows=""
	local proj_dir cutoff_s now_s cutoff wf_file file_mtime wf_tokens
	proj_dir="$(dirname "$file")"
	cutoff_s=$((SINCE_MINUTES * 60))
	now_s=$(date +%s)
	cutoff=$((now_s - cutoff_s))
	while IFS= read -r -d '' wf_file; do
		[[ "$wf_file" == "$file" ]] && continue
		file_mtime=$(stat -f %m "$wf_file" 2>/dev/null || echo 0)
		if [[ $file_mtime -ge $cutoff ]]; then
			# shellcheck disable=SC2016
			wf_tokens=$(jq -r '
          select(
            .isSidechain? != true
            and .message? != null
            and .message.role? == "assistant"
            and .message.usage? != null
          ) |
          ((.message.usage.input_tokens // 0)
            + (.message.usage.cache_creation_input_tokens // 0)
            + (.message.usage.cache_read_input_tokens // 0))
        ' "$wf_file" 2>/dev/null |
					awk '{ t += $1 } END { print (t > 0 ? t : 0) }' || true)
			wf_tokens=${wf_tokens:-0}
			wf_total_tokens=$((wf_total_tokens + wf_tokens))
			wf_files_rows="${wf_files_rows}$(basename "$wf_file")	${wf_tokens}"$'\n'
		fi
	done < <(find "$proj_dir" -maxdepth 1 -name "*.jsonl" -print0 2>/dev/null)
	printf '%s\n' "$wf_total_tokens"
	printf '%s' "$wf_files_rows"
}

_subagent_emit_blocks() {
	local sc_block_rows="$1"
	local sc_total_tokens="$2"
	local sc_total_turns="$3"
	local sc_total_tool_calls="$4"
	echo ""
	echo "Inline sidechain blocks:"
	if [[ -z "$sc_block_rows" ]]; then
		echo "(none — no sidechain assistant turns found)"
		return
	fi
	printf "| %5s | %8s | %5s | %9s |\n" "Block" "Tokens" "Turns" "ToolCalls"
	printf "|%s|%s|%s|%s|\n" "-------" "----------" "-------" "-----------"
	local blk=0 btok bturns btool
	while IFS=$'\t' read -r btok bturns btool; do
		[[ -z "$btok" ]] && continue
		blk=$((blk + 1))
		printf "| %5d | %8d | %5d | %9d |\n" "$blk" "$btok" "$bturns" "$btool"
	done <<<"$sc_block_rows"
	printf "| %5s | %8d | %5d | %9d |\n" "TOTAL" \
		"$sc_total_tokens" "$sc_total_turns" "$sc_total_tool_calls"
}

_subagent_emit_workflow() {
	local wf_files_rows="$1"
	local wf_total_tokens="$2"
	echo ""
	echo "Workflow session files (last ${SINCE_MINUTES}m):"
	if [[ -z "$wf_files_rows" ]]; then
		echo "(none — no workflow-session files found within the last ${SINCE_MINUTES}m)"
		return
	fi
	printf "| %-36s | %8s |\n" "File" "Tokens"
	printf "|%s|%s|\n" "--------------------------------------" "----------"
	local wf_name wf_tok
	while IFS=$'\t' read -r wf_name wf_tok; do
		[[ -z "$wf_name" ]] && continue
		printf "| %-36s | %8d |\n" "$wf_name" "$wf_tok"
	done <<<"$wf_files_rows"
	printf "| %-36s | %8d |\n" "TOTAL" "$wf_total_tokens"
}

_subagent_emit_ratio() {
	local main_chain_total="$1"
	local sc_total_tokens="$2"
	local wf_total_tokens="$3"
	local sub_total=$((sc_total_tokens + wf_total_tokens))
	echo ""
	printf "Main-chain tokens  : %d\n" "$main_chain_total"
	printf "Subagent tokens    : %d  (sidechains: %d  workflow: %d)\n" \
		"$sub_total" "$sc_total_tokens" "$wf_total_tokens"
	local ratio_str="N/A"
	local verdict="OK"
	if [[ $main_chain_total -gt 0 ]]; then
		local ratio_x100=$(((sub_total * 100) / main_chain_total))
		local ratio_int=$((ratio_x100 / 100))
		local ratio_frac=$((ratio_x100 % 100))
		ratio_str=$(printf "%d.%02d" "$ratio_int" "$ratio_frac")
		if [[ $ratio_x100 -ge 500 ]]; then
			verdict="DANGER"
		elif [[ $ratio_x100 -ge 200 ]]; then
			verdict="WARN"
		else
			verdict="OK"
		fi
	elif [[ $sub_total -gt 0 ]]; then
		ratio_str="∞"
		verdict="DANGER"
	fi
	printf "Ratio              : %s\n" "$ratio_str"
	printf "VERDICT            : %s\n" "$verdict"
	if [[ "$verdict" == "DANGER" ]]; then
		echo "  Subagent token cost is ≥5× the main chain — consider restructuring."
	elif [[ "$verdict" == "WARN" ]]; then
		echo "  Subagent token cost is ≥2× the main chain — review fan-out strategy."
	fi
}

_subagent_summary() {
	local file="$1"
	echo ""
	echo "--- SUBAGENT SUMMARY ---"
	if [[ "$SHOW_SIDECHAINS" != "true" && -z "${SINCE_MINUTES:-}" ]]; then
		echo "(subagent summary requires --sidechains and/or --since-minutes)"
		return
	fi
	local main_chain_total sc_total_tokens=0 sc_total_turns=0 sc_total_tool_calls=0
	local sc_block_rows="" wf_total_tokens=0 wf_files_rows=""
	main_chain_total=$(_subagent_main_tokens)
	if [[ "$SHOW_SIDECHAINS" == "true" ]]; then
		local sc_raw sc_blocks_tsv sc_sums
		sc_raw=$(_subagent_sidechain_raw "$file")
		if [[ -n "$sc_raw" ]]; then
			sc_blocks_tsv=$(_subagent_group_blocks "$sc_raw")
			if [[ -n "$sc_blocks_tsv" ]]; then
				sc_block_rows="$sc_blocks_tsv"
				sc_sums=$(_subagent_block_sums "$sc_blocks_tsv")
				if [[ -n "$sc_sums" ]]; then
					IFS=$'\t' read -r sc_total_tokens sc_total_turns sc_total_tool_calls <<<"$sc_sums"
					sc_total_tokens=${sc_total_tokens:-0}
					sc_total_turns=${sc_total_turns:-0}
					sc_total_tool_calls=${sc_total_tool_calls:-0}
				fi
			fi
		fi
	fi
	if [[ -n "${SINCE_MINUTES:-}" ]]; then
		local wf_blob
		wf_blob=$(_subagent_workflow_totals "$file")
		wf_total_tokens=$(printf '%s\n' "$wf_blob" | head -1)
		wf_files_rows=$(printf '%s\n' "$wf_blob" | tail -n +2)
	fi
	if [[ "$SHOW_SIDECHAINS" == "true" ]]; then
		_subagent_emit_blocks "$sc_block_rows" "$sc_total_tokens" \
			"$sc_total_turns" "$sc_total_tool_calls"
	fi
	if [[ -n "${SINCE_MINUTES:-}" ]]; then
		_subagent_emit_workflow "$wf_files_rows" "$wf_total_tokens"
	fi
	_subagent_emit_ratio "$main_chain_total" "$sc_total_tokens" "$wf_total_tokens"
}

