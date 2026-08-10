#!/opt/homebrew/bin/bash
# when: session-audit Step 0 — analyse a Claude session transcript and emit 9 signal
#   sections: session-duration (wall-clock span), session-header (turn/token overview),
#   context-growth-table (per-turn token growth), context-growth-summary (peak/final
#   stats), tool-name-counts (call-frequency table), tool-histogram (large-call
#   breakdown), scriptability-scoring (inline-script extraction candidates),
#   blast-radius (file-access breadth), repeated-calls (duplicate-call detection),
#   and subagent-summary (cross-sidechain agent-population overview).
#   Detects sessions where context ballooned, permissions were elevated, or long inline
#   scripts should be extracted.
#   With --sidechains: also analyse Agent-tool sidechain populations, grouped by
#   contiguous blocks, so subagent context growth is visible alongside the main chain.
#   With --since-minutes N: discover workflow-spawned JSONL files in the same project
#   dir modified within the last N minutes and run the analysis on each.
#   With --session-id <uuid>: resolve a specific session by UUID from Claude project dirs.
#   With --most-recent: select the next-newest session, skipping the current session.
#   With --list: list available sessions newest-first (UUID-prefix, mtime, title).
# usage: session-context-growth.sh [--threshold <tokens>] [--transcript <path>]
#   [--session-id <uuid>] [--most-recent] [--list [--project <slug>]]
#   [--sidechains] [--since-minutes <N>]
#   --threshold <n>     flag turns whose total context exceeds n tokens (default: 100000)
#   --transcript <p>    use this .jsonl file instead of auto-detecting the current session
#   --session-id <uuid> resolve <uuid>.jsonl from Claude project dirs and use as transcript
#   --most-recent       select the next-newest session, skipping the current session
#   --list              list available sessions newest-first (UUID-prefix, mtime, title)
#   --project <slug>    (with --list) override auto-detected project slug
#   --sidechains        also analyse each contiguous sidechain block found in the transcript
#   --since-minutes <N> discover and analyse all .jsonl files in the same project dir
#                       whose mtime is within the last N minutes (excludes the main file)
# portability: any
# approved: yes
set -euo pipefail

THRESHOLD=100000
EXPLICIT_TRANSCRIPT=""
SESSION_ID=""
MOST_RECENT=false
LIST_MODE=false
LIST_PROJECT=""
SHOW_SIDECHAINS=false
SINCE_MINUTES=""

while [[ $# -gt 0 ]]; do
	case "$1" in
	--threshold)
		THRESHOLD="$2"
		shift 2
		;;
	--transcript)
		EXPLICIT_TRANSCRIPT="$2"
		shift 2
		;;
	--session-id)
		SESSION_ID="$2"
		shift 2
		;;
	--most-recent)
		MOST_RECENT=true
		shift
		;;
	--list)
		LIST_MODE=true
		shift
		;;
	--project)
		LIST_PROJECT="$2"
		shift 2
		;;
	--sidechains)
		SHOW_SIDECHAINS=true
		shift
		;;
	--since-minutes)
		SINCE_MINUTES="$2"
		shift 2
		;;
	*)
		echo "Unknown option: $1" >&2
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
	echo "  Provided flags:" >&2
	[[ -n "$EXPLICIT_TRANSCRIPT" ]] && echo "    --transcript '$EXPLICIT_TRANSCRIPT'" >&2
	[[ -n "$SESSION_ID" ]] && echo "    --session-id '$SESSION_ID'" >&2
	[[ "$MOST_RECENT" == "true" ]] && echo "    --most-recent" >&2
	exit 1
fi
unset _count_sel

# ── Dependency check ──────────────────────────────────────────────────────────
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

# ── Project directory constants ───────────────────────────────────────────────
CLI_BASE="$HOME/.claude/projects"
XCODE_BASE="$HOME/Library/Developer/Xcode/CodingAssistant/ClaudeAgentConfig/projects"

# ── Common helper functions ───────────────────────────────────────────────────

# Slug convention: replace / and . with - (leading / becomes leading -)
# e.g. /Users/foo/.worktrees/bar → -Users-foo--worktrees-bar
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

# ── --list mode ───────────────────────────────────────────────────────────────
if [[ "$LIST_MODE" == "true" ]]; then
	if [[ -n "$LIST_PROJECT" ]]; then
		# Use provided project slug to find the dir
		project_dir=""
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
			exit 1
		fi
	else
		project_dir=$(_find_project_dir)
		if [[ -z "$project_dir" ]]; then
			echo "ERROR: no project directory found; use --project <slug> to specify" >&2
			exit 1
		fi
	fi
	echo "Sessions in: $project_dir"
	echo ""
	_list_sessions "$project_dir"
	exit 0
fi

# ── Locate current session transcript ────────────────────────────────────────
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
	# Find project dir and auto-detect current session, then skip it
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
	MAIN_REPO=$(git worktree list --porcelain 2>/dev/null | awk '/^worktree /{print $2; exit}')
	CURRENT_REPO=$(git rev-parse --show-toplevel)

	TRANSCRIPT=""
	for candidate_path in "$CURRENT_REPO" "$MAIN_REPO"; do
		[[ -z "$candidate_path" ]] && continue
		slug=$(_slug "$candidate_path")
		for base in "$XCODE_BASE" "$CLI_BASE"; do
			[[ -d "$base" ]] || continue
			# Exact slug match first, then prefix match (Xcode appends --swiftpm-xcode suffix)
			while IFS= read -r -d '' dir; do
				t=$(_newest_jsonl "$dir")
				if [[ -n "$t" ]]; then
					TRANSCRIPT="$t"
					break 3
				fi
			done < <(find "$base" -maxdepth 1 -type d \
				\( -name "$slug" -o -name "${slug}--*" \) -print0 2>/dev/null)
		done
	done

	# Fallback: most-recently-modified across all project dirs in either base
	if [[ -z "$TRANSCRIPT" ]]; then
		for base in "$XCODE_BASE" "$CLI_BASE"; do
			[[ -d "$base" ]] || continue
			t=$(find "$base" -maxdepth 2 -name "*.jsonl" -print0 2>/dev/null |
				xargs -0 ls -1t 2>/dev/null | head -1)
			if [[ -n "$t" ]]; then
				TRANSCRIPT="$t"
				break
			fi
		done
	fi
fi

if [[ -z "$TRANSCRIPT" || ! -f "$TRANSCRIPT" ]]; then
	echo "ERROR: no session transcript found under ~/.claude/projects or Xcode CodingAssistant dir" >&2
	exit 1
fi

# ── Per-invocation state shared across signal functions ───────────────────────
# These globals are set by _session_header and _tool_histogram, then consumed
# by the downstream signal functions within a single _analyse_transcript call.
_AT_TURN_DATA=""      # jq TSV output: per-turn token counts
_AT_HUMAN_TURNS=0     # scalar: SDK human turn count
_AT_TOOL_CALL_DATA="" # jq TSV output: per-tool-use rows
_AT_TURN=0            # scalar: assistant turn counter (set by _context_growth_table)
_AT_PEAK_TOTAL=0      # scalar: peak context tokens  (set by _context_growth_table)
_AT_FINAL_TOTAL=0     # scalar: final context tokens (set by _context_growth_table)
_AT_ABOVE_THRESHOLD=0 # scalar: turns above threshold (set by _context_growth_table)
_AT_LARGE_COUNT=-1    # -1 = no tool calls; 0 = calls but none large; N = N large calls
_AT_LARGE_CALLS=()    # array: rows for large tool calls (set by _tool_histogram)

# ── Signal function: session duration ────────────────────────────────────────
# Emits the wall-clock span of the session as the first output line of each
# analysis block. Applies sc_filter so sidechain blocks report their own span.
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

# ── Signal function: header + perm escalations ────────────────────────────────
# Sets _AT_TURN_DATA, _AT_HUMAN_TURNS, _AT_TOOL_CALL_DATA.
# Returns 1 (and prints the no-turns notice) when there are no assistant turns,
# signalling the dispatcher to skip all remaining signal functions.
_session_header() {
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

	# Permission mode sequence
	local perm_mode_data
	perm_mode_data=$(jq -r "
    select(($sc_filter) and .type? == \"user\") |
    .permissionMode // \"default\"
  " "$file" 2>/dev/null)

	# Tool-call data
	_AT_TOOL_CALL_DATA=$(jq -r "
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
  " "$file" 2>/dev/null)

	if [[ -z "$_AT_TURN_DATA" ]]; then
		echo "  (no assistant turns found)"
		return 1
	fi

	# ── Compute permission escalations ─────────────────────────────────────────
	local perm_escalations=0
	local perm_modes_used=""
	local prev_mode="default"
	while IFS= read -r mode; do
		if [[ "$prev_mode" == "default" && "$mode" != "default" ]]; then
			perm_escalations=$((perm_escalations + 1))
			if [[ "$perm_modes_used" != *"$mode"* ]]; then
				perm_modes_used="${perm_modes_used:+$perm_modes_used, }$mode"
			fi
		fi
		prev_mode="$mode"
	done <<<"$perm_mode_data"

	# ── Header ──────────────────────────────────────────────────────────────────
	printf "Human turns   : %d\n" "$_AT_HUMAN_TURNS"
	if [[ $perm_escalations -eq 0 ]]; then
		echo "Perm escalations: 0 (stayed in default mode throughout)"
	else
		echo "Perm escalations: $perm_escalations → modes used: $perm_modes_used"
	fi
	echo "Threshold     : $((THRESHOLD / 1000))k tokens"
	echo ""
}

# ── Signal function: context growth table ────────────────────────────────────
# Reads _AT_TURN_DATA; sets _AT_TURN, _AT_PEAK_TOTAL, _AT_FINAL_TOTAL,
# _AT_ABOVE_THRESHOLD.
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

# ── Signal function: tool name counts ────────────────────────────────────────
# Reads _AT_TOOL_CALL_DATA (set by _session_header).
# Emits a count+percentage table of tool calls sorted by frequency descending,
# followed by a "Total: N tool calls" line.
# Empty/no-tool-call transcript emits "(none)" instead of an empty table.
#
# Two-pass approach (D1): first pass counts total rows via wc -l on the
# extracted tool-name stream; second pass pipes to mlr which reads ENV["TOTAL"]
# to compute the percentage column without re-parsing the transcript.
_tool_name_counts() {
	echo ""
	echo "--- TOOL CALL COUNTS ---"

	if [[ -z "$_AT_TOOL_CALL_DATA" ]]; then
		echo "(none)"
		return
	fi

	# Extract tool name (first TSV column) from the pre-built _AT_TOOL_CALL_DATA.
	# Each row is: tool <TAB> size <TAB> lines <TAB> has_flow <TAB> has_shebang <TAB> is_sh_write <TAB> label
	# Use awk to isolate field 1, suppressing empty lines.
	local tool_stream
	tool_stream=$(printf '%s\n' "$_AT_TOOL_CALL_DATA" |
		awk -F'\t' 'NF > 0 && $1 != "" { print $1 }')

	local total
	total=$(printf '%s\n' "$tool_stream" | grep -c . 2>/dev/null || true)

	if [[ "$total" -eq 0 ]]; then
		echo "(none)"
		return
	fi

	# Print table header
	printf "| %-24s | %5s | %3s |\n" "Tool" "Count" "%"
	printf "|%s|%s|%s|\n" "--------------------------" "-------" "-----"

	# Second pass: pipe tool_stream as one-column NIDX input to mlr.
	# mlr stats1 counts per tool, then put computes percentage using ENV["TOTAL"],
	# then sort by count descending, then tool name ascending for tie-breaking.
	# Output: JSONL rows with fields: tool, n, pct (sorted by count desc).
	#
	# 'then' below is an mlr verb separator, not a bash keyword (SC1010 not applicable).
	# Single-quoted mlr DSL expressions intentionally suppress shell expansion (SC2016).
	local counts_rows
	# shellcheck disable=SC1010,SC2016
	counts_rows=$(printf '%s\n' "$tool_stream" |
		TOTAL="$total" mlr --nidx --fs $'\t' --ojsonl \
			label tool \
			then stats1 -a count -f tool -g tool \
			then rename tool_count,n \
			then put '$pct = int($n * 100 / int(ENV["TOTAL"]) + 0.5)' \
			then sort -rn -f n -f tool \
			2>/dev/null || true)

	if [[ -z "$counts_rows" ]]; then
		echo "(none)"
		return
	fi

	while IFS= read -r row; do
		[[ -z "$row" ]] && continue
		local tool n pct
		tool=$(printf '%s' "$row" | jq -r '.tool' 2>/dev/null || true)
		n=$(printf '%s' "$row" | jq -r '.n' 2>/dev/null || true)
		pct=$(printf '%s' "$row" | jq -r '.pct' 2>/dev/null || true)
		[[ -z "$tool" || -z "$n" ]] && continue
		printf "| %-24s | %5d | %3d |\n" "$tool" "$n" "$pct"
	done <<<"$counts_rows"

	printf "\nTotal: %d tool calls\n" "$total"
}

# ── Signal function: tool-call size histogram ─────────────────────────────────
# Reads _AT_TOOL_CALL_DATA.
# Sets _AT_LARGE_COUNT (-1 = no tool calls; 0 = calls but none large; N > 0)
# and _AT_LARGE_CALLS array.
# Emits the trailing blank line for the histogram section (or "No tool calls found."
# block) so that _scriptability_scoring can emit the scoring rows only.
#
# Pipeline (D1): jq normalises _AT_TOOL_CALL_DATA TSV to JSONL; mlr assigns
# bucket labels, aggregates counts per tool+bucket, and reshapes to a pivot table
# (one column per bucket, one row per tool); jq normalises the pivot JSONL to TSV
# with 0-defaults for absent buckets so the bash printer loop has fixed columns.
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

	# Collect large calls for _scriptability_scoring (no associative array needed)
	_AT_LARGE_CALLS=()
	_AT_LARGE_COUNT=0
	while IFS=$'\t' read -r tool size lines has_flow has_shebang is_sh_write lbl; do
		[[ -z "$tool" ]] && continue
		if [[ $size -ge 2000 ]]; then
			_AT_LARGE_CALLS+=("$tool	$size	$lines	$has_flow	$has_shebang	$is_sh_write	$lbl")
			_AT_LARGE_COUNT=$((_AT_LARGE_COUNT + 1))
		fi
	done <<<"$_AT_TOOL_CALL_DATA"

	printf "| %-22s | %6s | %9s | %8s | %6s |\n" \
		"Tool" "<100" "100-499" "500-1999" "2000+"
	printf "|%s|%s|%s|%s|%s|\n" \
		"------------------------" "--------" "-----------" "----------" "--------"

	# jq | mlr pipeline:
	#   mlr: label columns, cast size to int, assign bucket label, count per
	#        tool+bucket, rename count field, reshape to pivot (bucket → column),
	#        sort alphabetically by tool.
	#   jq: normalise pivot JSONL to TSV; supply 0 default for absent bucket columns.
	#
	# 'then' below is an mlr verb separator, not a bash keyword (SC1010 not applicable).
	# Single-quoted mlr DSL expressions intentionally suppress shell expansion (SC2016).

	local hist_rows mlr_pivot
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
	hist_rows=$(printf '%s\n' "$mlr_pivot" |
		jq -r '[
			.tool,
			(.tiny   // 0 | tonumber),
			(.small  // 0 | tonumber),
			(.medium // 0 | tonumber),
			(.large  // 0 | tonumber)
		  ] | @tsv' 2>/dev/null || true)

	while IFS=$'\t' read -r tool tiny small medium large; do
		[[ -z "$tool" ]] && continue
		printf "| %-22s | %6d | %9d | %8d | %6d |\n" \
			"$tool" "$tiny" "$small" "$medium" "$large"
	done <<<"$hist_rows"
}

# ── Signal function: scriptability scoring ────────────────────────────────────
# Reads _AT_LARGE_COUNT and _AT_LARGE_CALLS.
# _AT_LARGE_COUNT == -1: no tool calls (no output — _tool_histogram already
#   emitted its "No tool calls found." block with trailing blank).
# _AT_LARGE_COUNT == 0: tool calls exist but none large; emit only trailing blank.
# _AT_LARGE_COUNT > 0: emit scoring section header, rows, then trailing blank.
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

# ── Shared jq normalization for file-access signals ──────────────────────────
# Emits one JSONL record per Read/Write/Edit/Bash/Grep tool_use in the session,
# including both the file-path key (used by _blast_radius) and the broader key
# (used by _repeated_calls).  Accepts the same (file sc_filter) parameters as
# every other signal function so sidechain filtering is uniform.
#
# Each emitted record has fields:
#   tool   — tool name
#   path   — file_path for Read/Write/Edit; "(unknown)" for others
#   key    — path for Read/Write/Edit;
#             first 80 chars of first command line for Bash;
#             .input.pattern for Grep; "(unknown)" as fallback
#
# Only Read/Write/Edit records have a meaningful `path` value; Bash/Grep records
# carry "(unknown)" in that field.  Consumers filter on `tool` as needed.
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

# ── Signal function: blast radius ────────────────────────────────────────────
# Shows distinct file count and hot files (accessed 2+ times) for Read/Write/Edit.
# Uses _normalize_file_access to produce the normalized JSONL stream, then:
#   - mlr uniq -g path | wc -l  → distinct file count
#   - mlr stats1 count + filter  → hot-files table
_blast_radius() {
	local file="$1"
	local sc_filter="$2"

	echo ""
	echo "--- FILE BLAST RADIUS ---"

	# Build the normalized JSONL for Read/Write/Edit only (filter out Bash/Grep
	# since they carry path="(unknown)" and would skew the file count).
	local norm_stream
	# shellcheck disable=SC2016
	norm_stream=$(_normalize_file_access "$file" "$sc_filter" |
		jq -rc 'select(.tool | test("^(Read|Write|Edit)$"))' 2>/dev/null || true)

	if [[ -z "$norm_stream" ]]; then
		echo "(none — no Read/Write/Edit calls found)"
		return
	fi

	# Distinct file count: unique path values across all tools in the stream.
	local distinct_count
	# shellcheck disable=SC2016
	distinct_count=$(printf '%s\n' "$norm_stream" |
		mlr --jsonl uniq -g path |
		wc -l |
		tr -d ' ' || true)
	[[ -z "$distinct_count" ]] && distinct_count=0

	printf "Distinct files touched: %d\n" "$distinct_count"
	echo "Hot files (accessed 2+ times):"

	# Count per (tool, path), filter to count >= 2, sort descending.
	# 'then' is an mlr verb separator (SC1010 not applicable).
	# Single-quoted mlr DSL (SC2016).
	local hot_rows
	# shellcheck disable=SC1010,SC2016
	hot_rows=$(printf '%s\n' "$norm_stream" |
		mlr --jsonl \
			stats1 -a count -f path -g tool,path \
			then rename path_count,n \
			then filter '$n >= 2' \
			then sort -rn -f n \
			2>/dev/null || true)

	if [[ -z "$hot_rows" ]]; then
		echo "(none — no files accessed 2+ times)"
		return
	fi

	printf "| %-6s | %-46s | %5s |\n" "Tool" "Path" "Count"
	printf "|%s|%s|%s|\n" "--------" "------------------------------------------------" "-------"

	while IFS= read -r row; do
		[[ -z "$row" ]] && continue
		local tool path_val n
		tool=$(printf '%s' "$row" | jq -r '.tool' 2>/dev/null || true)
		path_val=$(printf '%s' "$row" | jq -r '.path' 2>/dev/null || true)
		n=$(printf '%s' "$row" | jq -r '.n' 2>/dev/null || true)
		[[ -z "$tool" || -z "$n" ]] && continue
		printf "| %-6s | %-46s | %5d |\n" "$tool" "$path_val" "$n"
	done <<<"$hot_rows"
}

# ── Signal function: repeated calls ──────────────────────────────────────────
# Shows calls where the same (tool, key) pair appears 3+ times.
# Read/Write/Edit: key = file_path
# Bash: key = first 80 chars of first command line
# Grep: key = .input.pattern
# Uses _normalize_file_access (all five tools) then mlr filter count >= 3.
_repeated_calls() {
	local file="$1"
	local sc_filter="$2"

	echo ""
	echo "--- REPEATED IDENTICAL CALLS (>=3 times) ---"

	# Full normalized stream (all five tools).
	local norm_stream
	norm_stream=$(_normalize_file_access "$file" "$sc_filter" || true)

	if [[ -z "$norm_stream" ]]; then
		echo "(none — no calls repeated 3+ times)"
		return
	fi

	# Count per (tool, key), filter to count >= 3, sort descending.
	# 'then' is an mlr verb separator (SC1010 not applicable).
	# Single-quoted mlr DSL (SC2016).
	local repeated_rows
	# shellcheck disable=SC1010,SC2016
	repeated_rows=$(printf '%s\n' "$norm_stream" |
		mlr --jsonl \
			stats1 -a count -f key -g tool,key \
			then rename key_count,n \
			then filter '$n >= 3' \
			then sort -rn -f n \
			2>/dev/null || true)

	if [[ -z "$repeated_rows" ]]; then
		echo "(none — no calls repeated 3+ times)"
		return
	fi

	printf "| %-6s | %-48s | %5s |\n" "Tool" "Key / Command" "Count"
	printf "|%s|%s|%s|\n" "--------" "--------------------------------------------------" "-------"

	local found=false
	while IFS= read -r row; do
		[[ -z "$row" ]] && continue
		local tool key_val n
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

# ── Signal function: subagent summary ────────────────────────────────────────
# Called once after main-chain analysis, before per-sidechain blocks.
# Consumes _AT_TURN_DATA (set by main-chain _session_header) for the main-chain
# total token count.
#
# If neither SHOW_SIDECHAINS nor SINCE_MINUTES is set, emits a graceful skip line.
#
# Inline sidechain pipeline (D1):
#   jq extracts per-sidechain-assistant rows (tokens, turns, tool_calls);
#   block grouping matches the existing sidechain block-detection logic;
#   datamash sums per-block rows to produce cross-block totals.
#
# Workflow file pipeline (D1):
#   jq extracts main-chain total tokens from each discovered file.
#
# Ratio: (sidechain_total + workflow_total) / main_chain_total
# Thresholds: >= 5.0 → DANGER; >= 2.0 → WARN; < 2.0 → OK
_subagent_summary() {
	local file="$1"

	echo ""
	echo "--- SUBAGENT SUMMARY ---"

	# Graceful skip when no subagent data sources are requested.
	if [[ "$SHOW_SIDECHAINS" != "true" && -z "$SINCE_MINUTES" ]]; then
		echo "(subagent summary requires --sidechains and/or --since-minutes)"
		return
	fi

	# ── Main-chain total tokens ───────────────────────────────────────────────
	# Sum input + cache_creation + cache_read across all main-chain turns.
	# _AT_TURN_DATA format: input_tok TAB cache_create_tok TAB cache_read_tok TAB output_tok
	local main_chain_total=0
	if [[ -n "$_AT_TURN_DATA" ]]; then
		main_chain_total=$(printf '%s\n' "$_AT_TURN_DATA" |
			awk -F'\t' '{ t += $1 + $2 + $3 } END { print (t > 0 ? t : 0) }')
	fi

	# ── Inline sidechain totals ───────────────────────────────────────────────
	local sc_total_tokens=0
	local sc_total_turns=0
	local sc_total_tool_calls=0
	local sc_block_rows=""

	if [[ "$SHOW_SIDECHAINS" == "true" ]]; then
		# Extract per-sidechain-assistant records: uuid, parentUuid, tokens, tool_calls
		# jq role: extraction and normalization only (D1)
		local sc_raw
		# shellcheck disable=SC2016
		sc_raw=$(jq -r '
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
    ' "$file" 2>/dev/null || true)

		if [[ -n "$sc_raw" ]]; then
			# Group into blocks using the same parentUuid-chain logic as the sidechain analysis.
			# Each block accumulates: tokens, turns, tool_calls.
			# Output: one TSV row per block: block_tokens TAB block_turns TAB block_tool_calls
			local sc_blocks_tsv=""
			local prev_uuid="" cur_block_tokens=0 cur_block_turns=0 cur_block_tool_calls=0
			local in_block=false

			while IFS=$'\t' read -r uuid parent_uuid tokens tool_calls; do
				[[ -z "$uuid" ]] && continue
				if [[ "$in_block" == "false" ]]; then
					# First record — start block
					cur_block_tokens=$tokens
					cur_block_turns=1
					cur_block_tool_calls=$tool_calls
					in_block=true
				elif [[ "$parent_uuid" == "$prev_uuid" ]]; then
					# Continuation of current block
					cur_block_tokens=$((cur_block_tokens + tokens))
					cur_block_turns=$((cur_block_turns + 1))
					cur_block_tool_calls=$((cur_block_tool_calls + tool_calls))
				else
					# New block — flush current block
					sc_blocks_tsv="${sc_blocks_tsv}${cur_block_tokens}	${cur_block_turns}	${cur_block_tool_calls}"$'\n'
					cur_block_tokens=$tokens
					cur_block_turns=1
					cur_block_tool_calls=$tool_calls
				fi
				prev_uuid="$uuid"
			done <<<"$sc_raw"
			# Flush final block
			if [[ "$in_block" == "true" ]]; then
				sc_blocks_tsv="${sc_blocks_tsv}${cur_block_tokens}	${cur_block_turns}	${cur_block_tool_calls}"$'\n'
			fi

			if [[ -n "$sc_blocks_tsv" ]]; then
				sc_block_rows="$sc_blocks_tsv"
				# datamash: sum each column across all blocks (D1)
				local sc_sums
				sc_sums=$(printf '%s' "$sc_blocks_tsv" |
					datamash sum 1 sum 2 sum 3 2>/dev/null || true)
				if [[ -n "$sc_sums" ]]; then
					IFS=$'\t' read -r sc_total_tokens sc_total_turns sc_total_tool_calls <<<"$sc_sums"
					# Defensive: ensure numeric
					sc_total_tokens=${sc_total_tokens:-0}
					sc_total_turns=${sc_total_turns:-0}
					sc_total_tool_calls=${sc_total_tool_calls:-0}
				fi
			fi
		fi
	fi

	# ── Workflow file totals ──────────────────────────────────────────────────
	local wf_total_tokens=0
	local wf_files_rows=""

	if [[ -n "$SINCE_MINUTES" ]]; then
		local proj_dir
		proj_dir="$(dirname "$file")"
		local cutoff_s=$((SINCE_MINUTES * 60))
		local now_s
		now_s=$(date +%s)
		local cutoff=$((now_s - cutoff_s))

		while IFS= read -r -d '' wf_file; do
			[[ "$wf_file" == "$file" ]] && continue
			local file_mtime
			file_mtime=$(stat -f %m "$wf_file" 2>/dev/null || echo 0)
			if [[ $file_mtime -ge $cutoff ]]; then
				# jq: extract main-chain token total for this workflow file (D1)
				# shellcheck disable=SC2016
				local wf_tokens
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
	fi

	# ── Emit per-block table (inline sidechains) ──────────────────────────────
	if [[ "$SHOW_SIDECHAINS" == "true" ]]; then
		echo ""
		echo "Inline sidechain blocks:"
		if [[ -z "$sc_block_rows" ]]; then
			echo "(none — no sidechain assistant turns found)"
		else
			printf "| %5s | %8s | %5s | %9s |\n" "Block" "Tokens" "Turns" "ToolCalls"
			printf "|%s|%s|%s|%s|\n" "-------" "----------" "-------" "-----------"
			local blk=0
			while IFS=$'\t' read -r btok bturns btool; do
				[[ -z "$btok" ]] && continue
				blk=$((blk + 1))
				printf "| %5d | %8d | %5d | %9d |\n" "$blk" "$btok" "$bturns" "$btool"
			done <<<"$sc_block_rows"
			printf "| %5s | %8d | %5d | %9d |\n" "TOTAL" \
				"$sc_total_tokens" "$sc_total_turns" "$sc_total_tool_calls"
		fi
	fi

	# ── Emit per-file table (workflow files) ─────────────────────────────────
	if [[ -n "$SINCE_MINUTES" ]]; then
		echo ""
		echo "Workflow session files (last ${SINCE_MINUTES}m):"
		if [[ -z "$wf_files_rows" ]]; then
			echo "(none — no workflow-session files found within the last ${SINCE_MINUTES}m)"
		else
			printf "| %-36s | %8s |\n" "File" "Tokens"
			printf "|%s|%s|\n" "--------------------------------------" "----------"
			while IFS=$'\t' read -r wf_name wf_tok; do
				[[ -z "$wf_name" ]] && continue
				printf "| %-36s | %8d |\n" "$wf_name" "$wf_tok"
			done <<<"$wf_files_rows"
			printf "| %-36s | %8d |\n" "TOTAL" "$wf_total_tokens"
		fi
	fi

	# ── Ratio and VERDICT ─────────────────────────────────────────────────────
	echo ""
	local sub_total=$((sc_total_tokens + wf_total_tokens))
	printf "Main-chain tokens  : %d\n" "$main_chain_total"
	printf "Subagent tokens    : %d  (sidechains: %d  workflow: %d)\n" \
		"$sub_total" "$sc_total_tokens" "$wf_total_tokens"

	local ratio_str="N/A"
	local verdict="OK"

	if [[ $main_chain_total -gt 0 ]]; then
		# Integer arithmetic: ratio * 100, then format as X.XX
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
		# Main chain is zero but there is subagent work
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

# ── Helper: analyse one JSONL file ───────────────────────────────────────────
# _analyse_transcript <file> <sidechain_filter_expr> <label>
#   sidechain_filter_expr: jq boolean expression for filtering on isSidechain
#   label: printed in the sub-header (e.g. "SUBAGENT 3 (sidechain)")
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

# ── Scriptability helpers (used by _scriptability_scoring) ───────────────────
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

# ── Main session header ───────────────────────────────────────────────────────
echo "=== SESSION CONTEXT GROWTH ==="
echo "Transcript    : $(basename "$(dirname "$TRANSCRIPT")")/$(basename "$TRANSCRIPT")"
echo ""

# ── Main-chain analysis ───────────────────────────────────────────────────────
_analyse_transcript "$TRANSCRIPT" ".isSidechain? != true" "MAIN CHAIN"

# ── Subagent summary ──────────────────────────────────────────────────────────
_subagent_summary "$TRANSCRIPT"

# ── Sidechain analysis ────────────────────────────────────────────────────────
if [[ "$SHOW_SIDECHAINS" == "true" ]]; then
	# Extract sidechain messages preserving order: emit uuid and parentUuid for each
	# isSidechain==true assistant message to detect contiguous blocks.
	# A new block starts when parentUuid of the current entry differs from the uuid
	# of the previous entry (i.e. a new Agent tool invocation begins).
	# We collect the block boundaries as arrays of line numbers (1-based) in the JSONL.
	# Strategy: build a list of (linenum, uuid, parentUuid) for sidechain assistant msgs,
	# then group into contiguous blocks.

	# Emit tab-separated: linenum TAB uuid TAB parentUuid
	# (linenum = position in JSONL for potential future use; group index is what matters)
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
	else
		# Group into contiguous blocks.
		# A block break occurs when the current parentUuid != previous uuid.
		# We track blocks by collecting uuids per block.
		block_uuids_list=() # space-separated uuid sets per block
		block_count=0
		prev_uuid=""
		current_block_uuids=""

		while IFS=$'\t' read -r uuid parent_uuid; do
			[[ -z "$uuid" ]] && continue
			if [[ -z "$prev_uuid" ]]; then
				# First sidechain message — start block 0
				current_block_uuids="$uuid"
				block_count=1
			elif [[ "$parent_uuid" == "$prev_uuid" ]]; then
				# Continuation of current block
				current_block_uuids="$current_block_uuids $uuid"
				block_uuids_list[block_count - 1]="$current_block_uuids"
			else
				# New block
				block_uuids_list[block_count - 1]="$current_block_uuids"
				current_block_uuids="$uuid"
				block_count=$((block_count + 1))
			fi
			prev_uuid="$uuid"
		done <<<"$sc_index_data"
		# Flush last block
		if [[ $block_count -gt 0 ]]; then
			block_uuids_list[block_count - 1]="$current_block_uuids"
		fi

		echo "Found $block_count sidechain block(s) in transcript."
		echo ""

		for i in $(seq 0 $((block_count - 1))); do
			subagent_num=$((i + 1))

			# Build a jq filter that selects messages whose uuid is in this block's set
			# We'll use the first uuid of each block as the "root" and walk via parentUuid.
			# Simpler: filter by a set membership check.
			# Collect all uuids for this block into a jq array literal.
			uuid_set="${block_uuids_list[$i]}"
			# Build a jq JSON array string for the block's uuids.
			# Stored without trailing [] to avoid shellcheck SC1087 false positive.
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

		unset block_uuids_list
	fi
fi

# ── Since-minutes: discover workflow-session files ────────────────────────────
if [[ -n "$SINCE_MINUTES" ]]; then
	PROJECT_DIR="$(dirname "$TRANSCRIPT")"
	CUTOFF_SECONDS=$((SINCE_MINUTES * 60))
	NOW=$(date +%s)
	CUTOFF=$((NOW - CUTOFF_SECONDS))

	echo "=== WORKFLOW SESSION FILES (last ${SINCE_MINUTES}m) ==="
	echo "Searching: $PROJECT_DIR"
	echo ""

	found_count=0
	found_files=()

	while IFS= read -r -d '' jsonl_file; do
		[[ "$jsonl_file" == "$TRANSCRIPT" ]] && continue
		# Get mtime in seconds since epoch (portable: stat -f %m on macOS)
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
		# Run self recursively on discovered file (main chain only, same threshold)
		/opt/homebrew/bin/bash "$0" --transcript "$wf_file" --threshold "$THRESHOLD" || true
		echo ""
	done

	unset found_files
fi
