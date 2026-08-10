#!/opt/homebrew/bin/bash
# when: session-audit Gather — pair tool_use/tool_result by tool_use_id, compute
#   timestamp delta, classify each call as ALLOWLISTED/BYPASS/INTERRUPTED_APPROVED/
#   UNLISTED_FAST/INTERRUPTED_DENIED. Auto-detects session transcript via --most-recent
#   or --session-id when --transcript is not supplied.
# usage: session-interrupt-audit.sh [--transcript <path>] [--most-recent]
#   [--session-id <uuid>] [--threshold-ms <n>]
# approved: yes
set -euo pipefail

THRESHOLD_MS=4000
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
	--threshold-ms)
		THRESHOLD_MS="${2:?--threshold-ms requires a value}"
		shift 2
		;;
	-h | --help)
		echo "Usage: session-interrupt-audit.sh [--transcript <path>] [--most-recent]" >&2
		echo "  [--session-id <uuid>] [--threshold-ms <n>]" >&2
		exit 0
		;;
	*)
		echo "Error: unknown argument: $1" >&2
		echo "Usage: session-interrupt-audit.sh [--transcript <path>] [--most-recent]" >&2
		echo "  [--session-id <uuid>] [--threshold-ms <n>]" >&2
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

# ── Project directory constants ───────────────────────────────────────────────
CLI_BASE="$HOME/.claude/projects"
XCODE_BASE="$HOME/Library/Developer/Xcode/CodingAssistant/ClaudeAgentConfig/projects"

# ── Helper functions (inlined from session-context-growth.sh, verbatim) ───────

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

# ── Pairing and classification ────────────────────────────────────────────────
# Use jq -s (slurp) to read all JSONL entries at once.
# Pass 1: build a map of tool_use_id → {permissionMode, ts} from user/tool_result entries.
# Pass 2: iterate assistant/tool_use entries; look up each in the map; classify.

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

# Extract tool_result entries: emit one line per entry in format:
# PERM=<permissionMode> TS=<timestamp> ID=<tool_use_id>
# Using named prefixes avoids bash read collapsing empty TAB fields.
jq -r '
  select(.type == "user") |
  . as $entry |
  (.message.content // [])[] |
  select(.type == "tool_result") |
  "PERM=" + ($entry.permissionMode // "") +
  "\tTS=" + ($entry.timestamp // "") +
  "\tID=" + .tool_use_id
' "$TRANSCRIPT" 2>/dev/null >"$WORK/results.tsv" || true

# Extract tool_use entries: one line per entry in format:
# ID=<id> NM=<name> CM=<cmd_first_line> TS=<timestamp>
# Named prefixes avoid bash read collapsing empty CMD fields (e.g. for Skill/Workflow).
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

# ── Build result lookup: id -> permissionMode + ts ────────────────────────────
# Write as individual files under $WORK/results/ keyed by tool_use_id.
# Each file contains two lines: line 1 = permissionMode (may be empty), line 2 = timestamp.
# Two-line format avoids bash read collapsing consecutive tab separators.
mkdir -p "$WORK/results"
while IFS=$'\t' read -r _pref_pmode _pref_ts _pref_id; do
	[[ -z "$_pref_id" ]] && continue
	_id="${_pref_id#ID=}"
	_pmode="${_pref_pmode#PERM=}"
	_ts="${_pref_ts#TS=}"
	[[ -z "$_id" ]] && continue
	# Write pmode on line 1, ts on line 2 to avoid empty-field collapse on read-back
	printf '%s\n%s\n' "$_pmode" "$_ts" >"$WORK/results/$_id"
done <"$WORK/results.tsv"

# ── Classify each tool_use ────────────────────────────────────────────────────
# Output rows use named-prefix format: CL=class NM=tool CM=cmd DM=delta_ms
# Named prefixes avoid bash read collapsing empty CM= fields (e.g. Skill/Workflow).
: >"$WORK/classified.tsv"

_write_classified() {
	printf 'CL=%s\tNM=%s\tCM=%s\tDM=%s\n' "$1" "$2" "$3" "$4" >>"$WORK/classified.tsv"
}

while IFS=$'\t' read -r _pref_id _pref_name _pref_cmd _pref_ts; do
	[[ -z "$_pref_id" ]] && continue
	_id="${_pref_id#ID=}"
	_name="${_pref_name#NM=}"
	_cmd="${_pref_cmd#CM=}"
	_use_ts="${_pref_ts#TS=}"
	[[ -z "$_id" ]] && continue

	if [[ ! -f "$WORK/results/$_id" ]]; then
		# No matching tool_result → INTERRUPTED_DENIED (best-effort)
		_write_classified "INTERRUPTED_DENIED" "$_name" "$_cmd" "-1"
		continue
	fi

	# Read pmode (line 1) and ts (line 2) from the two-line result file
	{ IFS= read -r _pmode && IFS= read -r _res_ts; } <"$WORK/results/$_id"

	# Classify by permissionMode first
	if [[ "$_pmode" == "dontAsk" ]]; then
		_write_classified "ALLOWLISTED" "$_name" "$_cmd" "0"
		continue
	fi
	if [[ "$_pmode" == "bypassPermissions" ]]; then
		_write_classified "BYPASS" "$_name" "$_cmd" "0"
		continue
	fi

	# permissionMode is null/empty — use timestamp delta
	if [[ -z "$_use_ts" || -z "$_res_ts" ]]; then
		_write_classified "UNKNOWN_TIMING" "$_name" "$_cmd" "-1"
		continue
	fi

	# Parse timestamps: strip fractional seconds and Z; convert to epoch ms
	_use_trunc="${_use_ts:0:23}" # YYYY-MM-DDTHH:MM:SS.mmm
	_res_trunc="${_res_ts:0:23}"

	# Extract milliseconds component (positions 20-22 after the decimal point)
	_use_base="${_use_trunc:0:19}"
	_use_frac="${_use_trunc:20:3}"
	_res_base="${_res_trunc:0:19}"
	_res_frac="${_res_trunc:20:3}"

	_use_frac="${_use_frac//[^0-9]/}"
	_res_frac="${_res_frac//[^0-9]/}"
	# Default to 0 if no fractional part parsed
	_use_frac=${_use_frac:-0}
	_res_frac=${_res_frac:-0}
	# Pad to 3 digits
	while [[ ${#_use_frac} -lt 3 ]]; do _use_frac="${_use_frac}0"; done
	while [[ ${#_res_frac} -lt 3 ]]; do _res_frac="${_res_frac}0"; done
	# Remove leading zeros to avoid octal interpretation
	_use_frac_dec=$((10#$_use_frac))
	_res_frac_dec=$((10#$_res_frac))

	_epoch_use=$(date -j -f "%Y-%m-%dT%H:%M:%S" "$_use_base" "+%s" 2>/dev/null) || {
		_write_classified "UNKNOWN_TIMING" "$_name" "$_cmd" "-1"
		continue
	}
	_epoch_res=$(date -j -f "%Y-%m-%dT%H:%M:%S" "$_res_base" "+%s" 2>/dev/null) || {
		_write_classified "UNKNOWN_TIMING" "$_name" "$_cmd" "-1"
		continue
	}

	_delta_ms=$(((_epoch_res - _epoch_use) * 1000 + _res_frac_dec - _use_frac_dec))
	[[ $_delta_ms -lt 0 ]] && _delta_ms=0

	if [[ $_delta_ms -gt $THRESHOLD_MS ]]; then
		_write_classified "INTERRUPTED_APPROVED" "$_name" "$_cmd" "$_delta_ms"
	else
		_write_classified "UNLISTED_FAST" "$_name" "$_cmd" "$_delta_ms"
	fi
done <"$WORK/uses.tsv"

# ── Aggregate per (classification, tool_name, cmd) ───────────────────────────
# For each group: count + average delta_ms
# Output: count TAB tool_name TAB cmd TAB avg_delta_ms TAB classification

declare -A _counts
declare -A _delta_sums

while IFS=$'\t' read -r _pref_cl _pref_nm _pref_cm _pref_dm; do
	[[ -z "$_pref_cl" ]] && continue
	_cls="${_pref_cl#CL=}"
	_name="${_pref_nm#NM=}"
	_cmd="${_pref_cm#CM=}"
	_delta="${_pref_dm#DM=}"
	_key="${_cls}|${_name}|${_cmd}"
	_cur_count="${_counts[$_key]:-0}"
	_counts[$_key]=$((_cur_count + 1))
	if [[ "$_delta" -gt 0 ]]; then
		_cur_sum="${_delta_sums[$_key]:-0}"
		_delta_sums[$_key]=$((_cur_sum + _delta))
	fi
done <"$WORK/classified.tsv"

# Write aggregated rows: cls TAB tool TAB cmd TAB count TAB avg_delta
: >"$WORK/aggregated.tsv"
for _key in "${!_counts[@]}"; do
	IFS='|' read -r _cls _name _cmd <<<"$_key"
	_count="${_counts[$_key]}"
	_sum="${_delta_sums[$_key]:-0}"
	if [[ "$_count" -gt 0 && "$_sum" -gt 0 ]]; then
		_avg=$((_sum / _count))
	else
		_avg=0
	fi
	# Use named-prefix format to avoid bash read collapsing empty _cmd fields.
	# Format: CLS=... NM=... CM=... CN=count AV=avg
	printf 'CLS=%s\tNM=%s\tCM=%s\tCN=%d\tAV=%d\n' \
		"$_cls" "$_name" "$_cmd" "$_count" "$_avg" >>"$WORK/aggregated.tsv"
done

# ── Emit structured output ────────────────────────────────────────────────────
echo "=== INTERRUPT AUDIT ==="
echo "threshold_ms: $THRESHOLD_MS"
echo "transcript: $TRANSCRIPT"

_emit_section() {
	local section_label="$1"
	local cls="$2"
	local best_effort="${3:-}"

	echo "--- $section_label ---"
	local found=false
	while IFS=$'\t' read -r _pref_c _pref_name _pref_cmd _pref_count _pref_avg; do
		local _c="${_pref_c#CLS=}"
		[[ "$_c" == "$cls" ]] || continue
		found=true
		local _name="${_pref_name#NM=}"
		local _cmd="${_pref_cmd#CM=}"
		local _count="${_pref_count#CN=}"
		local _avg="${_pref_avg#AV=}"
		local _label="$_name"
		if [[ -n "$_cmd" ]]; then
			_label="$_name  $(printf '%.60s' "$_cmd")"
		fi
		if [[ "$_avg" -gt 0 ]]; then
			printf '  %d  %s  delta_avg=%dms%s\n' "$_count" "$_label" "$_avg" "$best_effort"
		else
			printf '  %d  %s%s\n' "$_count" "$_label" "$best_effort"
		fi
	done <"$WORK/aggregated.tsv"
	if [[ "$found" != "true" ]]; then
		echo "  (none)"
	fi
}

_emit_section "Interrupted (approved, delta > threshold)" "INTERRUPTED_APPROVED"
_emit_section "Unlisted fast (null permissionMode, delta <= threshold)" "UNLISTED_FAST"
_emit_section "Interrupted (denied, best-effort)" "INTERRUPTED_DENIED" " (best-effort)"
_emit_section "Allowlisted" "ALLOWLISTED"
_emit_section "Bypass mode" "BYPASS"
_emit_section "Unknown timing (no timestamps)" "UNKNOWN_TIMING"

echo "=== END INTERRUPT AUDIT ==="
