#!/opt/homebrew/bin/bash
# when: session-audit Step 0 — show per-turn context-window growth, human turn count,
#   permission escalations, and a tool-call size histogram for the current session's
#   transcript, to detect sessions where context ballooned, permissions were elevated,
#   or long inline scripts should be extracted.
#   With --sidechains: also analyse Agent-tool sidechain populations, grouped by
#   contiguous blocks, so subagent context growth is visible alongside the main chain.
#   With --since-minutes N: discover workflow-spawned JSONL files in the same project
#   dir modified within the last N minutes and run the analysis on each.
# usage: session-context-growth.sh [--threshold <tokens>] [--transcript <path>]
#   [--sidechains] [--since-minutes <N>]
#   --threshold <n>     flag turns whose total context exceeds n tokens (default: 100000)
#   --transcript <p>    use this .jsonl file instead of auto-detecting the current session
#   --sidechains        also analyse each contiguous sidechain block found in the transcript
#   --since-minutes <N> discover and analyse all .jsonl files in the same project dir
#                       whose mtime is within the last N minutes (excludes the main file)
# approved: yes
set -euo pipefail

THRESHOLD=100000
EXPLICIT_TRANSCRIPT=""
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

# ── Locate current session transcript ────────────────────────────────────────
if [[ -n "$EXPLICIT_TRANSCRIPT" ]]; then
	TRANSCRIPT="$EXPLICIT_TRANSCRIPT"
else
	# Main repo path (first worktree entry) → Claude project slug
	MAIN_REPO=$(git worktree list --porcelain 2>/dev/null | awk '/^worktree /{print $2; exit}')
	CURRENT_REPO=$(git rev-parse --show-toplevel)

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

	# Claude CLI stores sessions under ~/.claude/projects/
	# Xcode extension stores sessions under ~/Library/Developer/Xcode/CodingAssistant/ClaudeAgentConfig/projects/
	CLI_BASE="$HOME/.claude/projects"
	XCODE_BASE="$HOME/Library/Developer/Xcode/CodingAssistant/ClaudeAgentConfig/projects"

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

if ! command -v jq >/dev/null 2>&1; then
	echo "ERROR: jq required but not found (brew install jq)" >&2
	exit 1
fi

# ── Helper: analyse one JSONL file ───────────────────────────────────────────
# _analyse_transcript <file> <sidechain_filter_expr> <label>
#   sidechain_filter_expr: jq boolean expression for filtering on isSidechain
#   label: printed in the sub-header (e.g. "SUBAGENT 3 (sidechain)")
_analyse_transcript() {
	local file="$1"
	local sc_filter="$2"
	local label="$3"

	# Per-turn context (filtered messages only)
	local turn_data
	turn_data=$(jq -r "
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
	local human_turns
	human_turns=$(jq -r "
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
	local tool_call_data
	tool_call_data=$(jq -r "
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

	if [[ -z "$turn_data" ]]; then
		echo "=== $label ==="
		echo "  (no assistant turns found)"
		echo ""
		return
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
	echo "=== $label ==="
	printf "Human turns   : %d\n" "$human_turns"
	if [[ $perm_escalations -eq 0 ]]; then
		echo "Perm escalations: 0 (stayed in default mode throughout)"
	else
		echo "Perm escalations: $perm_escalations → modes used: $perm_modes_used"
	fi
	echo "Threshold     : $((THRESHOLD / 1000))k tokens"
	echo ""

	# ── Context growth table ────────────────────────────────────────────────────
	printf "| %4s | %8s | %7s | %6s | %7s | %6s | %s\n" \
		"Turn" "Context" "Delta" "Input" "Cached" "Output" "Flag"
	printf "|%s|%s|%s|%s|%s|%s|%s\n" \
		"------" "----------" "---------" "--------" "---------" "--------" "------"

	local turn=0
	local prev_total=0
	local peak_total=0
	local above_threshold=0
	local final_total=0

	while IFS=$'\t' read -r input_tok cache_create_tok cache_read_tok output_tok; do
		turn=$((turn + 1))
		local total
		total=$((input_tok + cache_create_tok + cache_read_tok))
		local delta
		delta=$((total - prev_total))
		[[ $total -gt $peak_total ]] && peak_total=$total
		[[ $total -gt $THRESHOLD ]] && above_threshold=$((above_threshold + 1))
		final_total=$total

		local flag=""
		if [[ $total -gt 180000 ]]; then
			flag="DANGER"
		elif [[ $total -gt $THRESHOLD ]]; then
			flag="WARN"
		fi

		printf "| %4d | %6dk   | %+5dk   | %4dk   | %5dk   | %4dk   | %-6s |\n" \
			"$turn" "$((total / 1000))" "$((delta / 1000))" \
			"$((input_tok / 1000))" "$((cache_create_tok / 1000))" "$((output_tok / 1000))" "$flag"

		prev_total=$total
	done <<<"$turn_data"

	# ── Summary ─────────────────────────────────────────────────────────────────
	echo ""
	echo "--- SUMMARY ---"
	printf "Human turns       : %d\n" "$human_turns"
	printf "Assistant turns   : %d\n" "$turn"
	printf "Peak context      : %dk tokens\n" "$((peak_total / 1000))"
	printf "Final context     : %dk tokens\n" "$((final_total / 1000))"
	printf "Turns above %dk   : %d\n" "$((THRESHOLD / 1000))" "$above_threshold"
	echo ""

	if [[ $peak_total -gt 180000 ]]; then
		echo "VERDICT: DANGER — context exceeded 180k tokens."
		echo "  This session would have benefited from subagent fan-out (/workflow or Agent tool)."
		echo "  Identify the heaviest phases and consider partitioning them into sub-context agents."
	elif [[ $peak_total -gt $THRESHOLD ]]; then
		echo "VERDICT: WARN — context exceeded $((THRESHOLD / 1000))k token threshold."
		echo "  For similar multi-phase work, consider a workflow to keep per-agent contexts smaller."
	else
		echo "VERDICT: OK — context stayed within bounds."
	fi

	# ── Tool-call size histogram + scriptability scoring ──────────────────────
	if [[ -z "$tool_call_data" ]]; then
		echo ""
		echo "No tool calls found."
		echo ""
		return
	fi

	echo ""
	echo "--- TOOL CALL SIZE HISTOGRAM ---"

	# Buckets: tiny(<100), small(100-499), medium(500-1999), large(2000+)
	declare -A b_tiny b_small b_medium b_large
	declare -a large_calls=()
	local large_count=0

	while IFS=$'\t' read -r tool size lines has_flow has_shebang is_sh_write lbl; do
		[[ -z "$tool" ]] && continue
		if [[ $size -lt 100 ]]; then
			b_tiny[$tool]=$((${b_tiny[$tool]:-0} + 1))
		elif [[ $size -lt 500 ]]; then
			b_small[$tool]=$((${b_small[$tool]:-0} + 1))
		elif [[ $size -lt 2000 ]]; then
			b_medium[$tool]=$((${b_medium[$tool]:-0} + 1))
		else
			b_large[$tool]=$((${b_large[$tool]:-0} + 1))
			large_calls+=("$tool	$size	$lines	$has_flow	$has_shebang	$is_sh_write	$lbl")
			large_count=$((large_count + 1))
		fi
	done <<<"$tool_call_data"

	declare -A all_tools
	for t in "${!b_tiny[@]}" "${!b_small[@]}" "${!b_medium[@]}" "${!b_large[@]}"; do
		all_tools[$t]=1
	done

	printf "| %-22s | %6s | %9s | %8s | %6s |\n" \
		"Tool" "<100" "100-499" "500-1999" "2000+"
	printf "|%s|%s|%s|%s|%s|\n" \
		"------------------------" "--------" "-----------" "----------" "--------"

	for tool in $(printf '%s\n' "${!all_tools[@]}" | sort); do
		printf "| %-22s | %6d | %9d | %8d | %6d |\n" \
			"$tool" \
			"${b_tiny[$tool]:-0}" \
			"${b_small[$tool]:-0}" \
			"${b_medium[$tool]:-0}" \
			"${b_large[$tool]:-0}"
	done

	if [[ $large_count -gt 0 ]]; then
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
		done < <(printf '%s\n' "${large_calls[@]}" | sort -t$'\t' -k2 -rn)
	fi

	echo ""

	# Reset arrays for potential re-use (unset and re-declare in caller scope not needed
	# since this is a function — local declare is sufficient for isolation)
	unset b_tiny b_small b_medium b_large large_calls all_tools
}

# ── Scriptability helpers (used by _analyse_transcript) ──────────────────────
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
		declare -a block_uuids_list # space-separated uuid sets per block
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
	declare -a found_files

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
