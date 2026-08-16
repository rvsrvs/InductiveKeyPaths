#!/usr/bin/env bash
# session-context-growth-signals-lib.sh — sourceable helpers for session-context-growth.sh.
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
[[ -n "${_SESSION_CONTEXT_GROWTH_SIGNALS_LIB_SOURCED:-}" ]] && return 0
_SESSION_CONTEXT_GROWTH_SIGNALS_LIB_SOURCED=1
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "session-context-growth-signals-lib.sh" || {
    unset _SESSION_CONTEXT_GROWTH_SIGNALS_LIB_SOURCED
    return 1
}

_session_duration() {
	local file="$1"
	local sc_filter="$2"

	# Extract all timestamps for messages passing sc_filter, sorted oldest-first.
	# `.timestamp` is a top-level field (ISO 8601, may include fractional seconds).
	# Fractional seconds are stripped to the first 19 characters before parsing.
	local ts_sorted
	ts_sorted=$(jq -r "select(($sc_filter) and .timestamp != null) | .timestamp" \
		"$file" 2>/dev/null | sort || true)

	local ts_count
	ts_count=$(printf '%s\n' "$ts_sorted" | grep -c . 2>/dev/null || true)

	if [[ "$ts_count" -lt 2 ]]; then
		echo "Duration: (unavailable)"
		return
	fi

	local ts_first ts_last
	ts_first=$(printf '%s\n' "$ts_sorted" | head -1)
	ts_last=$(printf '%s\n' "$ts_sorted" | tail -1)

	# Truncate to 19 chars (YYYY-MM-DDTHH:MM:SS) before passing to date -j.
	local ts_first_trunc ts_last_trunc
	ts_first_trunc="${ts_first:0:19}"
	ts_last_trunc="${ts_last:0:19}"

	local epoch_first epoch_last
	epoch_first=$(date -j -f '%Y-%m-%dT%H:%M:%S' -u "$ts_first_trunc" '+%s' 2>/dev/null || true)
	epoch_last=$(date -j -f '%Y-%m-%dT%H:%M:%S' -u "$ts_last_trunc" '+%s' 2>/dev/null || true)

	if [[ -z "$epoch_first" || -z "$epoch_last" ]]; then
		echo "Duration: (unavailable)"
		return
	fi

	local span_secs=$((epoch_last - epoch_first))
	local hh=$((span_secs / 3600))
	local mm=$(((span_secs % 3600) / 60))
	local ss=$((span_secs % 60))

	# Normalise timestamps to Zulu notation for display (strip fractional seconds)
	local start_z="${ts_first_trunc}Z"
	local end_z="${ts_last_trunc}Z"

	printf "Duration      : %02d:%02d:%02d  (%s → %s)\n" \
		"$hh" "$mm" "$ss" "$start_z" "$end_z"
}

_session_header_collect() {
	local file="$1"
	local sc_filter="$2"
	# Per-turn context (filtered messages only)
	_AT_TURN_DATA=$(jq -r "
    select(
      ($sc_filter)
      and .message? != null
      and .message.role? == \"assistant\"
      and .message.usage? != null
    ) |
    [
      (.message.usage.input_tokens                    // 0),
      (.message.usage.cache_creation_input_tokens     // 0),
      (.message.usage.cache_read_input_tokens         // 0),
      (.message.usage.output_tokens                   // 0)
    ] | @tsv
  " "$file" 2>/dev/null)

	# Human turn count (only meaningful for main chain; sidechain may have none)
	_AT_HUMAN_TURNS=$(jq -r "
    select(
      ($sc_filter)
      and .type? == \"user\"
      and .promptSource? == \"sdk\"
      and (.message.content[]? | type == \"object\" and .type? == \"text\") != null
    ) | \"x\"
  " "$file" 2>/dev/null | wc -l | tr -d ' ')

	_AT_TOOL_CALL_DATA=$(_session_header_tool_data "$file" "$sc_filter")
}

_session_header_tool_data() {
	local file="$1"
	local sc_filter="$2"
	jq -r "
    select(
      ($sc_filter)
      and .message? != null
      and .message.role? == \"assistant\"
    ) |
    .message.content[]? |
    select(.type? == \"tool_use\") |
    . as \$e |
    (\$e.name) as \$t |
    (
      if   \$t == \"Bash\"  then (\$e.input.command  // \"\")
      elif \$t == \"Write\" then (\$e.input.content  // \"\")
      elif \$t == \"Edit\"  then (\$e.input.new_string // \"\")
      else (\$e.input | tojson)
      end
    ) as \$body |
    {
      tool:        \$t,
      size:        (\$body | length),
      lines:       (\$body | split(\"\n\") | length),
      has_flow:    (\$body | test(\"\\\\bif\\\\b|\\\\bfor\\\\b|\\\\bwhile\\\\b|\\\\bcase\\\\b|\\\\bfunction\\\\b\")),
      has_shebang: (\$body | startswith(\"#!\")),
      is_sh_write: (\$t == \"Write\" and ((\$e.input.file_path // \"\") | endswith(\".sh\"))),
      label: (
        if   \$t == \"Bash\"  then (\$body | split(\"\n\")[0] | .[0:90])
        elif \$t == \"Write\" then (\$e.input.file_path // \"\" | .[0:90])
        elif \$t == \"Edit\"  then (\$e.input.file_path // \"\" | .[0:90])
        else (\$e.input | tojson | .[0:90])
        end
      )
    } |
    [.tool, (.size|tostring), (.lines|tostring),
     (.has_flow|tostring), (.has_shebang|tostring), (.is_sh_write|tostring),
     .label] | @tsv
  " "$file" 2>/dev/null
}

_session_header_print() {
	local perm_mode_data="$1"
	local perm_escalations=0
	local perm_modes_used=""
	local prev_mode="default"
	local mode
	while IFS= read -r mode; do
		if [[ "$prev_mode" == "default" && "$mode" != "default" ]]; then
			perm_escalations=$((perm_escalations + 1))
			if [[ "$perm_modes_used" != *"$mode"* ]]; then
				perm_modes_used="${perm_modes_used:+$perm_modes_used, }$mode"
			fi
		fi
		prev_mode="$mode"
	done <<<"$perm_mode_data"
	printf "Human turns   : %d\n" "$_AT_HUMAN_TURNS"
	if [[ $perm_escalations -eq 0 ]]; then
		echo "Perm escalations: 0 (stayed in default mode throughout)"
	else
		echo "Perm escalations: $perm_escalations → modes used: $perm_modes_used"
	fi
	echo "Threshold     : $((THRESHOLD / 1000))k tokens"
	echo ""
}

_session_header() {
	local file="$1"
	local sc_filter="$2"
	local perm_mode_data
	_session_header_collect "$file" "$sc_filter"
	perm_mode_data=$(jq -r "
    select(($sc_filter) and .type? == \"user\") |
    .permissionMode // \"default\"
  " "$file" 2>/dev/null)
	if [[ -z "$_AT_TURN_DATA" ]]; then
		echo "  (no assistant turns found)"
		return 1
	fi
	_session_header_print "$perm_mode_data"
}

_context_growth_table() {
	printf "| %4s | %8s | %7s | %6s | %7s | %6s | %s\n" \
		"Turn" "Context" "Delta" "Input" "Cached" "Output" "Flag"
	printf "|%s|%s|%s|%s|%s|%s|%s\n" \
		"------" "----------" "---------" "--------" "---------" "--------" "------"

	_AT_TURN=0
	local prev_total=0
	_AT_PEAK_TOTAL=0
	_AT_ABOVE_THRESHOLD=0
	_AT_FINAL_TOTAL=0

	while IFS=$'\t' read -r input_tok cache_create_tok cache_read_tok output_tok; do
		_AT_TURN=$((_AT_TURN + 1))
		local total
		total=$((input_tok + cache_create_tok + cache_read_tok))
		local delta
		delta=$((total - prev_total))
		[[ $total -gt $_AT_PEAK_TOTAL ]] && _AT_PEAK_TOTAL=$total
		[[ $total -gt $THRESHOLD ]] && _AT_ABOVE_THRESHOLD=$((_AT_ABOVE_THRESHOLD + 1))
		_AT_FINAL_TOTAL=$total

		local flag=""
		if [[ $total -gt 180000 ]]; then
			flag="DANGER"
		elif [[ $total -gt $THRESHOLD ]]; then
			flag="WARN"
		fi

		printf "| %4d | %6dk   | %+5dk   | %4dk   | %5dk   | %4dk   | %-6s |\n" \
			"$_AT_TURN" "$((total / 1000))" "$((delta / 1000))" \
			"$((input_tok / 1000))" "$((cache_create_tok / 1000))" "$((output_tok / 1000))" "$flag"

		prev_total=$total
	done <<<"$_AT_TURN_DATA"
}

# ── Signal function: context growth summary + verdict ─────────────────────────
# Reads _AT_HUMAN_TURNS, _AT_TURN, _AT_PEAK_TOTAL, _AT_FINAL_TOTAL,
# _AT_ABOVE_THRESHOLD.
_context_growth_summary() {
	echo ""
	echo "--- SUMMARY ---"
	printf "Human turns       : %d\n" "$_AT_HUMAN_TURNS"
	printf "Assistant turns   : %d\n" "$_AT_TURN"
	printf "Peak context      : %dk tokens\n" "$((_AT_PEAK_TOTAL / 1000))"
	printf "Final context     : %dk tokens\n" "$((_AT_FINAL_TOTAL / 1000))"
	printf "Turns above %dk   : %d\n" "$((THRESHOLD / 1000))" "$_AT_ABOVE_THRESHOLD"
	echo ""

	if [[ $_AT_PEAK_TOTAL -gt 180000 ]]; then
		echo "VERDICT: DANGER — context exceeded 180k tokens."
		echo "  This session would have benefited from subagent fan-out (/workflow or Agent tool)."
		echo "  Identify the heaviest phases and consider partitioning them into sub-context agents."
	elif [[ $_AT_PEAK_TOTAL -gt $THRESHOLD ]]; then
		echo "VERDICT: WARN — context exceeded $((THRESHOLD / 1000))k token threshold."
		echo "  For similar multi-phase work, consider a workflow to keep per-agent contexts smaller."
	else
		echo "VERDICT: OK — context stayed within bounds."
	fi
}

