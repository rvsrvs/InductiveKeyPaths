#!/opt/homebrew/bin/bash
# portability: any
# when: after a plan-implement, skill-review, wiki-audit, or other workflow-driven skill completes —
#   aggregates context growth and scriptability findings across all spawned subagent sessions
# usage: session-subagent-audit.sh [--since-minutes N] [--sidechains] [--top N] [--verbose]
#   [--transcript <path>]
#   --since-minutes N   pass-through to session-context-growth.sh; discover workflow-session
#                       files modified in the last N minutes (default: 90)
#   --sidechains        include sidechain analysis of the main session (default: off)
#   --top N             cap subagents shown in rollup by peak context (default: 10)
#   --verbose           include full per-subagent output (default: SCRIPT-verdict calls only)
#   --transcript <p>    override main transcript auto-detection
# approved: yes

set -euo pipefail

SINCE_MINUTES=90
SINCE_MINUTES_EXPLICIT=false
SHOW_SIDECHAINS=false
TOP_N=10
VERBOSE=false
EXPLICIT_TRANSCRIPT=""

while [[ $# -gt 0 ]]; do
	case "$1" in
	--since-minutes)
		SINCE_MINUTES="$2"
		SINCE_MINUTES_EXPLICIT=true
		shift 2
		;;
	--sidechains)
		SHOW_SIDECHAINS=true
		shift
		;;
	--top)
		TOP_N="$2"
		shift 2
		;;
	--verbose)
		VERBOSE=true
		shift
		;;
	--transcript)
		EXPLICIT_TRANSCRIPT="$2"
		shift 2
		;;
	*)
		echo "Unknown option: $1" >&2
		exit 1
		;;
	esac
done

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SCG="$SCRIPT_DIR/session-context-growth.sh"

if [[ ! -x "$SCG" ]]; then
	echo "ERROR: session-context-growth.sh not found or not executable at: $SCG" >&2
	exit 1
fi

if ! command -v jq >/dev/null 2>&1; then
	echo "ERROR: jq required but not found (brew install jq)" >&2
	exit 1
fi

# ── Helper: extract one named field from session-context-growth.sh summary output ──
# _extract_peak_context <output>  → integer (thousands of tokens)
_extract_peak_context() {
	grep -m1 'Peak context' <<<"$1" | grep -oE '[0-9]+k' | grep -oE '[0-9]+' || echo "0"
}

# _extract_turns <output>  → integer
_extract_turns() {
	grep -m1 'Assistant turns' <<<"$1" | grep -oE '[0-9]+$' || echo "0"
}

# _extract_verdict_pairs <output>
# Returns tab-separated: label TAB verdict_line
# Label is the content of the preceding table row (the "Label / Verdict" cell).
_extract_verdict_pairs() {
	local output="$1"
	local prev_label=""
	while IFS= read -r line; do
		# Row format: | score | tool | size | lines | flow | shebang | label |
		if echo "$line" | grep -qE '^\| +[0-9]+ \|'; then
			prev_label=$(echo "$line" | awk -F'|' '{print $8}' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
		fi
		# Verdict line: |       |      ...     | → SCRIPT ...
		if echo "$line" | grep -qE '^\|[[:space:]]+\|.*→ SCRIPT'; then
			verdict="${line##*→ }"
			echo "${prev_label}	${verdict}"
		fi
	done <<<"$output"
}

# ── Run main session analysis ────────────────────────────────────────────────
echo "=== SESSION SUBAGENT AUDIT ==="
echo "Show sidechains: $SHOW_SIDECHAINS"
echo "Top N         : $TOP_N"
echo ""

# Build args for main session call
main_args=("--since-minutes" "$SINCE_MINUTES")
[[ "$SHOW_SIDECHAINS" == "true" ]] && main_args+=("--sidechains")
[[ -n "$EXPLICIT_TRANSCRIPT" ]] && main_args+=("--transcript" "$EXPLICIT_TRANSCRIPT")

echo "--- Running main session analysis ---"
if ! MAIN_OUTPUT=$(/opt/homebrew/bin/bash "$SCG" "${main_args[@]}" 2>&1); then
	echo "ERROR: session-context-growth.sh failed" >&2
	echo "$MAIN_OUTPUT" >&2
	exit 1
fi

# Extract transcript path from the main output header line
# "Transcript    : <dir>/<file>"
MAIN_TRANSCRIPT_REL=$(echo "$MAIN_OUTPUT" | grep -m1 'Transcript' | awk '{print $NF}')
# Resolve the project dir (parent of the transcript file basename)
# We need the full path — re-derive from session-context-growth.sh by running it with --transcript <path>
# Since we only have the relative basename, we scan the known locations.
_find_full_path() {
	local rel="$1"
	local base_name
	base_name="${rel##*/}"
	# Try the two known project bases.
	local CLI_BASE="$HOME/.claude/projects"
	local XCODE_BASE="$HOME/Library/Developer/Xcode/CodingAssistant/ClaudeAgentConfig/projects"
	for base in "$XCODE_BASE" "$CLI_BASE"; do
		[[ -d "$base" ]] || continue
		local candidate="$base/$rel"
		if [[ -f "$candidate" ]]; then
			echo "$candidate"
			return
		fi
		# Try just basename inside any project dir
		while IFS= read -r -d '' f; do
			echo "$f"
			return
		done < <(find "$base" -maxdepth 2 -name "$base_name" -print0 2>/dev/null)
	done
}

PROJECT_DIR=""
MAIN_TRANSCRIPT_FULL=$(_find_full_path "$MAIN_TRANSCRIPT_REL")
if [[ -n "$MAIN_TRANSCRIPT_FULL" && -f "$MAIN_TRANSCRIPT_FULL" ]]; then
	PROJECT_DIR=$(dirname "$MAIN_TRANSCRIPT_FULL")
fi

# ── Derive window from session start timestamp if not explicitly supplied ─────
# Bug 7225775c: the 90-minute default is a guess; long plan-implement runs may
# exceed it and silently miss subagent sessions. When --since-minutes was not
# provided, extract the first .timestamp from the main transcript, compute
# elapsed minutes to now (rounding up), and override SINCE_MINUTES.
if [[ "$SINCE_MINUTES_EXPLICIT" == "false" && -n "$MAIN_TRANSCRIPT_FULL" && -f "$MAIN_TRANSCRIPT_FULL" ]]; then
	first_ts=$(jq -r 'select(.timestamp != null) | .timestamp' "$MAIN_TRANSCRIPT_FULL" 2>/dev/null | head -1)
	if [[ -n "$first_ts" ]]; then
		# Convert ISO-8601 timestamp to epoch seconds (macOS date -j -f)
		first_epoch=$(date -j -f "%Y-%m-%dT%H:%M:%S" "${first_ts%%.*}" "+%s" 2>/dev/null || echo "")
		if [[ -n "$first_epoch" ]]; then
			NOW_EPOCH=$(date +%s)
			elapsed_secs=$((NOW_EPOCH - first_epoch))
			# Round up to nearest minute, add 1-minute buffer
			derived_minutes=$(((elapsed_secs + 59) / 60 + 1))
			SINCE_MINUTES=$derived_minutes
		fi
	fi
fi

if [[ "$SINCE_MINUTES_EXPLICIT" == "true" ]]; then
	echo "Since-minutes : $SINCE_MINUTES (explicit)"
else
	echo "Since-minutes : $SINCE_MINUTES (derived from session start)"
fi
echo ""

if [[ "$VERBOSE" == "true" ]]; then
	echo ""
	echo "=== MAIN SESSION OUTPUT ==="
	echo "$MAIN_OUTPUT"
	echo ""
fi

# ── Extract main session summary metrics ─────────────────────────────────────
MAIN_PEAK=$(_extract_peak_context "$MAIN_OUTPUT")
MAIN_TURNS=$(_extract_turns "$MAIN_OUTPUT")
MAIN_TRANSCRIPT_SHORT="$MAIN_TRANSCRIPT_REL"

# ── Discover and analyse workflow session files ───────────────────────────────
# We do this ourselves (not via --since-minutes passthrough) so we can capture
# per-file metrics for the rollup table.
declare -a subagent_sessions # parallel arrays: one entry per discovered file
declare -a subagent_peaks
declare -a subagent_turns
declare -a subagent_verdicts_raw # raw SCRIPT-verdict pair output per session

subagent_count=0

if [[ -n "$PROJECT_DIR" && -d "$PROJECT_DIR" ]]; then
	CUTOFF_SECONDS=$((SINCE_MINUTES * 60))
	NOW=$(date +%s)
	CUTOFF=$((NOW - CUTOFF_SECONDS))

	while IFS= read -r -d '' jsonl_file; do
		[[ "$jsonl_file" == "$MAIN_TRANSCRIPT_FULL" ]] && continue
		file_mtime=$(stat -f %m "$jsonl_file" 2>/dev/null || echo 0)
		if [[ $file_mtime -ge $CUTOFF ]]; then
			subagent_file_output=$(/opt/homebrew/bin/bash "$SCG" \
				--transcript "$jsonl_file" 2>&1) || true
			if [[ -n "$subagent_file_output" ]]; then
				file_peak=$(_extract_peak_context "$subagent_file_output")
				file_turns=$(_extract_turns "$subagent_file_output")
				file_verdicts=$(_extract_verdict_pairs "$subagent_file_output")

				subagent_sessions+=("$(basename "$jsonl_file")")
				subagent_peaks+=("$file_peak")
				subagent_turns+=("$file_turns")
				subagent_verdicts_raw+=("$file_verdicts")
				subagent_count=$((subagent_count + 1))

				if [[ "$VERBOSE" == "true" ]]; then
					echo "=== SUBAGENT FILE: $(basename "$jsonl_file") ==="
					echo "$subagent_file_output"
					echo ""
				fi
			fi
		fi
	done < <(find "$PROJECT_DIR" -maxdepth 1 -name "*.jsonl" -print0 2>/dev/null)
fi

echo "Found $subagent_count workflow-session file(s) within the last ${SINCE_MINUTES}m."
echo ""

# ── Build rollup table ────────────────────────────────────────────────────────
# Combine main session + subagent sessions into a ranked list by peak context.
# Format: rank, session, turns, peak_ctx (k tokens), SCRIPT verdicts count

# Prepare combined rows as "peak TAB turns TAB session" for sorting
declare -a combined_rows
combined_rows=("${MAIN_PEAK}	${MAIN_TURNS}	main (${MAIN_TRANSCRIPT_SHORT})")

# Accumulate SCRIPT verdicts from all sessions (main + all subagents) for deduplication
declare -A all_verdict_labels # label → verdict text (deduplicated across all sessions)

_accumulate_verdicts() {
	local pairs="$1"
	local source="$2"
	if [[ -z "$pairs" ]]; then
		return
	fi
	while IFS=$'\t' read -r lbl verdict; do
		[[ -z "$lbl" ]] && continue
		local key
		key=$(echo "$lbl" | sed 's/^[[:space:]]*//' | cut -c1-80)
		if [[ -z "${all_verdict_labels[$key]+_}" ]]; then
			all_verdict_labels[$key]="${verdict} [seen in: ${source}]"
		else
			# Append source reference
			all_verdict_labels[$key]="${all_verdict_labels[$key]}, ${source}"
		fi
	done <<<"$pairs"
}

# Accumulate main session verdicts
MAIN_VERDICTS=$(_extract_verdict_pairs "$MAIN_OUTPUT")
_accumulate_verdicts "$MAIN_VERDICTS" "main"

# Accumulate subagent verdicts and build combined_rows
if [[ $subagent_count -gt 0 ]]; then
	for i in $(seq 0 $((subagent_count - 1))); do
		combined_rows+=("${subagent_peaks[$i]}	${subagent_turns[$i]}	${subagent_sessions[$i]}")
		_accumulate_verdicts "${subagent_verdicts_raw[$i]:-}" "${subagent_sessions[$i]}"
	done
fi

# Sort combined_rows by peak context descending (field 1, numeric)
# Print at most TOP_N rows
echo "=== SUBAGENT ROLLUP ==="
printf "| %4s | %-50s | %5s | %8s | %s\n" \
	"Rank" "Session" "Turns" "Peak Ctx" "SCRIPT verdicts"
printf "|%s|%s|%s|%s|%s\n" \
	"------" "----------------------------------------------------" "-------" "----------" "----------"

# Sort via temp file approach to avoid mapfile (zsh-safe: while-read)
rank=0
while IFS=$'\t' read -r peak turns session; do
	rank=$((rank + 1))
	[[ $rank -gt $TOP_N ]] && break
	printf "| %4d | %-50s | %5s | %6sk   | %s\n" \
		"$rank" "$session" "$turns" "$peak" "(see below)"
done < <(printf '%s\n' "${combined_rows[@]+"${combined_rows[@]}"}" | sort -t$'\t' -k1 -rn)

echo ""

# ── SCRIPT-verdict deduplication output ──────────────────────────────────────
echo "=== TOP SCRIPT-VERDICT CALLS (score ≥ 8, deduplicated by label) ==="
echo ""

verdict_count=0
# bash 5.3 raises "unbound variable" on ${#all_verdict_labels[@]} under set -u when
# the associative array is empty (bug 980e25931b2a).  Disable nounset for this block.
set +u
if [[ ${#all_verdict_labels[@]} -eq 0 ]]; then
	echo "  (no SCRIPT-verdict calls found across all sessions)"
else
	for key in "${!all_verdict_labels[@]}"; do
		verdict_info="${all_verdict_labels[$key]}"
		echo "  Label : $key"
		echo "  Verdict: $verdict_info"
		echo ""
		verdict_count=$((verdict_count + 1))
	done
fi
set -u

echo "=== SUMMARY ==="
echo "Main session peak context : ${MAIN_PEAK}k tokens"
echo "Subagent sessions found   : $subagent_count"
echo "SCRIPT-verdict calls found: $verdict_count"
echo ""
