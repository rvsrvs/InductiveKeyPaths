#!/usr/bin/env bash
# session-interrupt-audit-classify-lib.sh — pair, classify, aggregate, emit.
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
[[ -n "${_SESSION_INTERRUPT_AUDIT_CLASSIFY_LIB_SOURCED:-}" ]] && return 0
_SESSION_INTERRUPT_AUDIT_CLASSIFY_LIB_SOURCED=1

_write_classified() {
	printf 'CL=%s\tNM=%s\tCM=%s\tDM=%s\n' "$1" "$2" "$3" "$4" >>"$WORK/classified.tsv"
}

sia_extract_pairs() {
	jq -r '
  select(.type == "user") |
  . as $entry |
  (.message.content // [])[] |
  select(.type == "tool_result") |
  "PERM=" + ($entry.permissionMode // "") +
  "\tTS=" + ($entry.timestamp // "") +
  "\tID=" + .tool_use_id
' "$TRANSCRIPT" 2>/dev/null >"$WORK/results.tsv" || true
	jq -r '
  select(.type == "assistant") |
  . as $entry |
  (.message.content // [])[] |
  select(.type == "tool_use") |
  "ID=" + .id +
  "\tNM=" + .name +
  "\tCM=" + (.input.command // "" | split("\n")[0]) +
  "\tTS=" + ($entry.timestamp // "")
' "$TRANSCRIPT" 2>/dev/null >"$WORK/uses.tsv" || true
	mkdir -p "$WORK/results"
	while IFS=$'\t' read -r _pref_pmode _pref_ts _pref_id; do
		[[ -z "$_pref_id" ]] && continue
		_id="${_pref_id#ID=}"
		_pmode="${_pref_pmode#PERM=}"
		_ts="${_pref_ts#TS=}"
		[[ -z "$_id" ]] && continue
		printf '%s\n%s\n' "$_pmode" "$_ts" >"$WORK/results/$_id"
	done <"$WORK/results.tsv"
}

sia_delta_ms() {
	local use_ts="$1" res_ts="$2"
	local use_trunc res_trunc use_base use_frac res_base res_frac
	local use_frac_dec res_frac_dec epoch_use epoch_res
	use_trunc="${use_ts:0:23}"
	res_trunc="${res_ts:0:23}"
	use_base="${use_trunc:0:19}"
	use_frac="${use_trunc:20:3}"
	res_base="${res_trunc:0:19}"
	res_frac="${res_trunc:20:3}"
	use_frac="${use_frac//[^0-9]/}"
	res_frac="${res_frac//[^0-9]/}"
	use_frac=${use_frac:-0}
	res_frac=${res_frac:-0}
	while [[ ${#use_frac} -lt 3 ]]; do use_frac="${use_frac}0"; done
	while [[ ${#res_frac} -lt 3 ]]; do res_frac="${res_frac}0"; done
	use_frac_dec=$((10#$use_frac))
	res_frac_dec=$((10#$res_frac))
	epoch_use=$(date -j -f "%Y-%m-%dT%H:%M:%S" "$use_base" "+%s" 2>/dev/null) || return 1
	epoch_res=$(date -j -f "%Y-%m-%dT%H:%M:%S" "$res_base" "+%s" 2>/dev/null) || return 1
	_delta_ms=$(((epoch_res - epoch_use) * 1000 + res_frac_dec - use_frac_dec))
	[[ $_delta_ms -lt 0 ]] && _delta_ms=0
	return 0
}

sia_classify_one() {
	local id="$1" name="$2" cmd="$3" use_ts="$4"
	local pmode res_ts
	if [[ ! -f "$WORK/results/$id" ]]; then
		_write_classified "INTERRUPTED_DENIED" "$name" "$cmd" "-1"
		return 0
	fi
	{ IFS= read -r pmode && IFS= read -r res_ts; } <"$WORK/results/$id"
	if [[ "$pmode" == "dontAsk" ]]; then
		_write_classified "ALLOWLISTED" "$name" "$cmd" "0"
		return 0
	fi
	if [[ "$pmode" == "bypassPermissions" ]]; then
		_write_classified "BYPASS" "$name" "$cmd" "0"
		return 0
	fi
	if [[ -z "$use_ts" || -z "$res_ts" ]]; then
		_write_classified "UNKNOWN_TIMING" "$name" "$cmd" "-1"
		return 0
	fi
	if ! sia_delta_ms "$use_ts" "$res_ts"; then
		_write_classified "UNKNOWN_TIMING" "$name" "$cmd" "-1"
		return 0
	fi
	if [[ $_delta_ms -gt $THRESHOLD_MS ]]; then
		_write_classified "INTERRUPTED_APPROVED" "$name" "$cmd" "$_delta_ms"
	else
		_write_classified "UNLISTED_FAST" "$name" "$cmd" "$_delta_ms"
	fi
}

sia_classify_uses() {
	local pref_id pref_name pref_cmd pref_ts
	: >"$WORK/classified.tsv"
	while IFS=$'\t' read -r pref_id pref_name pref_cmd pref_ts; do
		[[ -z "$pref_id" ]] && continue
		sia_classify_one "${pref_id#ID=}" "${pref_name#NM=}" "${pref_cmd#CM=}" "${pref_ts#TS=}"
	done <"$WORK/uses.tsv"
}

sia_aggregate() {
	declare -A _counts
	declare -A _delta_sums
	local pref_cl pref_nm pref_cm pref_dm cls name cmd delta key cur_count cur_sum
	local count sum avg
	while IFS=$'\t' read -r pref_cl pref_nm pref_cm pref_dm; do
		[[ -z "$pref_cl" ]] && continue
		cls="${pref_cl#CL=}"
		name="${pref_nm#NM=}"
		cmd="${pref_cm#CM=}"
		delta="${pref_dm#DM=}"
		key="${cls}|${name}|${cmd}"
		cur_count="${_counts[$key]:-0}"
		_counts[$key]=$((cur_count + 1))
		if [[ "$delta" -gt 0 ]]; then
			cur_sum="${_delta_sums[$key]:-0}"
			_delta_sums[$key]=$((cur_sum + delta))
		fi
	done <"$WORK/classified.tsv"
	: >"$WORK/aggregated.tsv"
	for key in "${!_counts[@]}"; do
		IFS='|' read -r cls name cmd <<<"$key"
		count="${_counts[$key]}"
		sum="${_delta_sums[$key]:-0}"
		if [[ "$count" -gt 0 && "$sum" -gt 0 ]]; then
			avg=$((sum / count))
		else
			avg=0
		fi
		printf 'CLS=%s\tNM=%s\tCM=%s\tCN=%d\tAV=%d\n' \
			"$cls" "$name" "$cmd" "$count" "$avg" >>"$WORK/aggregated.tsv"
	done
}

_emit_section() {
	local section_label="$1"
	local cls="$2"
	local best_effort="${3:-}"
	local found=false pref_c pref_name pref_cmd pref_count pref_avg
	local c name cmd count avg label
	echo "--- $section_label ---"
	while IFS=$'\t' read -r pref_c pref_name pref_cmd pref_count pref_avg; do
		c="${pref_c#CLS=}"
		[[ "$c" == "$cls" ]] || continue
		found=true
		name="${pref_name#NM=}"
		cmd="${pref_cmd#CM=}"
		count="${pref_count#CN=}"
		avg="${pref_avg#AV=}"
		label="$name"
		if [[ -n "$cmd" ]]; then
			label="$name  $(printf '%.60s' "$cmd")"
		fi
		if [[ "$avg" -gt 0 ]]; then
			printf '  %d  %s  delta_avg=%dms%s\n' "$count" "$label" "$avg" "$best_effort"
		else
			printf '  %d  %s%s\n' "$count" "$label" "$best_effort"
		fi
	done <"$WORK/aggregated.tsv"
	if [[ "$found" != "true" ]]; then
		echo "  (none)"
	fi
}

sia_emit_report() {
	echo "=== INTERRUPT AUDIT ==="
	echo "threshold_ms: $THRESHOLD_MS"
	echo "transcript: $TRANSCRIPT"
	_emit_section "Interrupted (approved, delta > threshold)" "INTERRUPTED_APPROVED"
	_emit_section "Unlisted fast (null permissionMode, delta <= threshold)" "UNLISTED_FAST"
	_emit_section "Interrupted (denied, best-effort)" "INTERRUPTED_DENIED" " (best-effort)"
	_emit_section "Allowlisted" "ALLOWLISTED"
	_emit_section "Bypass mode" "BYPASS"
	_emit_section "Unknown timing (no timestamps)" "UNKNOWN_TIMING"
	echo "=== END INTERRUPT AUDIT ==="
}

sia_run_audit() {
	sia_extract_pairs
	sia_classify_uses
	sia_aggregate
	sia_emit_report
}
