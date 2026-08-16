#!/usr/bin/env bash
# session-context-growth-run-lib.sh — sourceable helpers for session-context-growth.sh.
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
[[ -n "${_SESSION_CONTEXT_GROWTH_RUN_LIB_SOURCED:-}" ]] && return 0
_SESSION_CONTEXT_GROWTH_RUN_LIB_SOURCED=1
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "session-context-growth-run-lib.sh" || {
    unset _SESSION_CONTEXT_GROWTH_RUN_LIB_SOURCED
    return 1
}

_run_sidechain_blocks() {
	local TRANSCRIPT="$1"
	local sc_index_data
	sc_index_data=$(jq -r '
    select(
      .isSidechain? == true
      and .message? != null
      and .message.role? == "assistant"
      and .message.usage? != null
    ) |
    [(.uuid // ""), (.parentMessageUuid // .parentUuid // "")] | @tsv
  ' "$TRANSCRIPT" 2>/dev/null || true)
	if [[ -z "$sc_index_data" ]]; then
		echo "=== SIDECHAINS ==="
		echo "  (no sidechain assistant turns found in transcript)"
		echo ""
		return
	fi
	_run_sidechain_blocks_grouped "$TRANSCRIPT" "$sc_index_data"
}

_run_sidechain_blocks_grouped() {
	local TRANSCRIPT="$1"
	local sc_index_data="$2"
	local block_uuids_list=()
	local block_count=0 prev_uuid="" current_block_uuids=""
	local uuid parent_uuid
	while IFS=$'\t' read -r uuid parent_uuid; do
		[[ -z "$uuid" ]] && continue
		if [[ -z "$prev_uuid" ]]; then
			current_block_uuids="$uuid"
			block_count=1
		elif [[ "$parent_uuid" == "$prev_uuid" ]]; then
			current_block_uuids="$current_block_uuids $uuid"
			block_uuids_list[block_count - 1]="$current_block_uuids"
		else
			block_uuids_list[block_count - 1]="$current_block_uuids"
			current_block_uuids="$uuid"
			block_count=$((block_count + 1))
		fi
		prev_uuid="$uuid"
	done <<<"$sc_index_data"
	if [[ $block_count -gt 0 ]]; then
		block_uuids_list[block_count - 1]="$current_block_uuids"
	fi
	echo "Found $block_count sidechain block(s) in transcript."
	echo ""
	_run_sidechain_analyse_blocks "$TRANSCRIPT" "$block_count" "${block_uuids_list[@]}"
}

_run_sidechain_analyse_blocks() {
	local TRANSCRIPT="$1"
	local block_count="$2"
	shift 2
	local block_uuids_list=("$@")
	local i subagent_num uuid_set jq_uuid_inner first u jq_uuid_array sc_filter
	for i in $(seq 0 $((block_count - 1))); do
		subagent_num=$((i + 1))
		uuid_set="${block_uuids_list[$i]}"
		jq_uuid_inner=""
		first=true
		for u in $uuid_set; do
			if [[ "$first" == "true" ]]; then
				jq_uuid_inner="\"$u\""
				first=false
			else
				jq_uuid_inner+=",\"$u\""
			fi
		done
		jq_uuid_array="[$jq_uuid_inner]"
		sc_filter=".isSidechain? == true and ([.uuid // \"\"] | inside($jq_uuid_array))"
		_analyse_transcript "$TRANSCRIPT" "$sc_filter" "SUBAGENT $subagent_num (sidechain)"
	done
}

_run_since_minutes() {
	local TRANSCRIPT="$1"
	local PROJECT_DIR CUTOFF_SECONDS NOW CUTOFF
	PROJECT_DIR="$(dirname "$TRANSCRIPT")"
	CUTOFF_SECONDS=$((SINCE_MINUTES * 60))
	NOW=$(date +%s)
	CUTOFF=$((NOW - CUTOFF_SECONDS))
	echo "=== WORKFLOW SESSION FILES (last ${SINCE_MINUTES}m) ==="
	echo "Searching: $PROJECT_DIR"
	echo ""
	local found_count=0 found_files=() jsonl_file file_mtime wf_file
	while IFS= read -r -d '' jsonl_file; do
		[[ "$jsonl_file" == "$TRANSCRIPT" ]] && continue
		file_mtime=$(stat -f %m "$jsonl_file" 2>/dev/null || echo 0)
		if [[ $file_mtime -ge $CUTOFF ]]; then
			found_files+=("$jsonl_file")
			found_count=$((found_count + 1))
		fi
	done < <(find "$PROJECT_DIR" -maxdepth 1 -name "*.jsonl" -print0 2>/dev/null)
	echo "Found $found_count workflow-session file(s) within the last $SINCE_MINUTES minutes."
	echo ""
	for wf_file in "${found_files[@]+"${found_files[@]}"}"; do
		echo "--- Workflow file: $(basename "$wf_file") ---"
		/opt/homebrew/bin/bash "$0" --transcript "$wf_file" --threshold "$THRESHOLD" || true
		echo ""
	done
}

_run_session_analysis() {
	local TRANSCRIPT="$1"
	echo "=== SESSION CONTEXT GROWTH ==="
	echo "Transcript    : $(basename "$(dirname "$TRANSCRIPT")")/$(basename "$TRANSCRIPT")"
	echo ""
	_analyse_transcript "$TRANSCRIPT" ".isSidechain? != true" "MAIN CHAIN"
	_subagent_summary "$TRANSCRIPT"
	if [[ "${SHOW_SIDECHAINS:-false}" == "true" ]]; then
		_run_sidechain_blocks "$TRANSCRIPT"
	fi
	if [[ -n "${SINCE_MINUTES:-}" ]]; then
		_run_since_minutes "$TRANSCRIPT"
	fi
}
