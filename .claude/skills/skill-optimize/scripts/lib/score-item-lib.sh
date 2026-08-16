#!/usr/bin/env bash
# score-item-lib.sh — per-item traces, oracle, and JSON for score.sh.
# Not an executable. Sourced by the driver; no set -e (caller owns errexit).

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
[[ -n "${_SCORE_ITEM_LIB_SOURCED:-}" ]] && return 0
_SCORE_ITEM_LIB_SOURCED=1

score_item_is_mutation() {
	local item_dir="$1"
	if [[ -f "$item_dir/oracle.swift" ]] &&
		grep -q 'MUTATION-ORACLE CONTRACT\|mutation oracle\|must fail\|intentionally broken' \
			"$item_dir/oracle.swift" 2>/dev/null; then
		printf '1'
	else
		printf '0'
	fi
}

score_write_deferred_trace() {
	local dest="$1" phase="$2" extra="$3"
	{
		printf 'skill-optimize score.sh: %s phase\n' "$phase"
		printf 'skill: %s\n' "$SKILL"
		printf 'round: %s\n' "$ROUND"
		printf 'item: %s\n' "$item_id"
		printf '%s\n' "$extra"
	} >"$dest"
}

score_store() {
	/opt/homebrew/bin/bash "$SCRIPT_DIR/store-traces.sh" "$SKILL" "$ROUND" "$item_id" "$1" "$2"
}

score_item_setup() {
	item_id=$(basename "$item_dir")
	item_scratch="$SCRATCH_DIR/$item_id"
	mkdir -p "$item_scratch"
	is_mutation_oracle="$(score_item_is_mutation "$item_dir")"
	cp "$CANDIDATE_PATH" "$item_scratch/SKILL.md"
	[[ -f "$item_dir/input.md" ]] && cp "$item_dir/input.md" "$item_scratch/input.md"
	[[ -f "$item_dir/oracle.swift" ]] && cp "$item_dir/oracle.swift" "$item_scratch/oracle.swift"
	score_write_deferred_trace "$item_scratch/build.txt" "build" \
		"candidate: ${CANDIDATE_PATH}"$'\n'"is_mutation_oracle: ${is_mutation_oracle}"$'\n'"build: DEFERRED (no Swift oracle compilation in Phase 2; full build invocation in Phase 4 SKILL.md)"
	score_store "build" "$item_scratch/build.txt"
	score_write_deferred_trace "$item_scratch/test.txt" "test" \
		"is_mutation_oracle: ${is_mutation_oracle}"$'\n'"test: DEFERRED (Swift Testing invocation requires SKILL.md Phase 4)"
	score_store "test" "$item_scratch/test.txt"
	score_write_deferred_trace "$item_scratch/law-verify.txt" "law-verify" \
		"is_mutation_oracle: ${is_mutation_oracle}"$'\n'"law-verify: DEFERRED (requires candidate SKILL.md application + build in Phase 4)"
	score_store "law-verify" "$item_scratch/law-verify.txt"
}

score_oracle_swift() {
	local oracle_out="$item_scratch/oracle-compiler.txt" oracle_exit=0 missing_imports=""
	/usr/bin/swiftc -parse-as-library "$item_dir/oracle.swift" \
		-o "$item_scratch/oracle-bin" >"$oracle_out" 2>&1 || oracle_exit=$?
	if grep -q "no such module" "$oracle_out" 2>/dev/null; then
		missing_imports=$(grep "no such module" "$oracle_out" |
			sed "s/.*no such module '\\([^']*\\)'.*/\\1/" | sort -u | tr '\n' ',' | sed 's/,$//')
	fi
	{
		printf 'skill-optimize score.sh: oracle phase\n'
		printf 'skill: %s\nround: %s\nitem: %s\n' "$SKILL" "$ROUND" "$item_id"
		printf 'is_mutation_oracle: %s\n' "$is_mutation_oracle"
		printf 'oracle.swift: present (%s bytes)\n' "$(wc -c <"$item_dir/oracle.swift" | tr -d ' ')"
		printf 'oracle_mode: swift\nswiftc_exit: %s\n' "$oracle_exit"
		printf '%s\n' '--- swiftc output ---'
		cat "$oracle_out"
		printf '%s\n' '--- end swiftc output ---'
	} >"$oracle_trace"
	if [[ -n "$missing_imports" ]]; then
		printf 'oracle: PARTIAL (missing imports: %s)\n' "$missing_imports" >>"$oracle_trace"
		oracle_passed=0
	elif [[ $is_mutation_oracle -eq 1 ]]; then
		if [[ $oracle_exit -ne 0 ]]; then
			printf 'oracle: PASS (mutation oracle correctly failed compilation; exit=%s)\n' "$oracle_exit" >>"$oracle_trace"
			oracle_passed=1
		else
			printf 'oracle: FAIL (mutation oracle compiled cleanly — expected compilation failure; exit=0)\n' >>"$oracle_trace"
			oracle_passed=0
		fi
	elif [[ $oracle_exit -eq 0 ]]; then
		printf 'oracle: PASS (compilation succeeded; exit=0)\n' >>"$oracle_trace"
		oracle_passed=1
	else
		printf 'oracle: FAIL (compilation failed; exit=%s)\n' "$oracle_exit" >>"$oracle_trace"
		oracle_passed=0
	fi
}

score_item_oracle() {
	oracle_trace="$item_scratch/oracle.txt"
	oracle_passed=0
	if [[ -f "$item_dir/oracle.swift" ]]; then
		if [[ "$ORACLE_MODE" == "swift" ]]; then
			score_oracle_swift
		else
			{
				printf 'skill-optimize score.sh: oracle phase\n'
				printf 'skill: %s\nround: %s\nitem: %s\n' "$SKILL" "$ROUND" "$item_id"
				printf 'is_mutation_oracle: %s\n' "$is_mutation_oracle"
				printf 'oracle.swift: present (%s bytes)\n' "$(wc -c <"$item_dir/oracle.swift" | tr -d ' ')"
				printf 'oracle: DEFERRED (Swift oracle execution requires Phase 4 build pipeline)\n'
				printf 'oracle_exit: 0 (deferred; real exit captured after Phase 4 integration)\n'
			} >"$oracle_trace"
		fi
	else
		{
			printf 'skill-optimize score.sh: oracle phase\n'
			printf 'oracle.swift: MISSING for item %s\n' "$item_id"
			printf 'oracle: SKIP (no oracle.swift found)\n'
		} >"$oracle_trace"
	fi
	score_store "oracle" "$oracle_trace"
}

score_item_result() {
	passes_correct=0
	fails_broken=0
	if [[ "$ORACLE_MODE" == "swift" && -f "$item_dir/oracle.swift" ]]; then
		if [[ $is_mutation_oracle -eq 1 ]]; then
			if [[ $oracle_passed -eq 1 ]]; then
				passes_correct=1
			elif ! grep -q 'oracle: PARTIAL' "$oracle_trace" 2>/dev/null; then
				fails_broken=1
			fi
		elif [[ $oracle_passed -eq 1 ]]; then
			passes_correct=1
		fi
	fi
	local item_tokens=0 pass_rate="0.0"
	if [[ -f "$item_dir/oracle.swift" ]]; then
		item_tokens=$("$SCRIPT_DIR/token-count.sh" "$item_dir/oracle.swift" | grep -o '"lines":[0-9]*' | cut -d: -f2 || echo 0)
	fi
	[[ $passes_correct -gt 0 ]] && pass_rate="1.0"
	total_passes_correct=$((total_passes_correct + passes_correct))
	total_fails_broken=$((total_fails_broken + fails_broken))
	total_items=$((total_items + 1))
	items_json_lines+=("{\"item\":\"$item_id\",\"passes_correct\":$passes_correct,\"fails_broken\":$fails_broken,\"pass_rate\":$pass_rate,\"lm_calls\":0,\"tokens\":$item_tokens}")
}

score_write_json() {
	local items_array="" i overall_pass_rate="0.0" score_json
	: "${candidate_tokens:=0}"
	for ((i = 0; i < ${#items_json_lines[@]}; i++)); do
		[[ $i -gt 0 ]] && items_array="${items_array},"
		items_array="${items_array}${items_json_lines[$i]}"
	done
	if [[ $total_items -gt 0 && $total_passes_correct -gt 0 ]]; then
		overall_pass_rate=$(printf '%d/%d' "$total_passes_correct" "$total_items")
	fi
	score_json="$ROUND_DIR/score.json"
	{
		printf '{\n  "skill": "%s",\n  "round": %s,\n  "candidate": "%s",\n' "$SKILL" "$ROUND" "$CANDIDATE_PATH"
		printf '  "total_items": %s,\n  "passes_correct": %s,\n  "fails_broken": %s,\n' \
			"$total_items" "$total_passes_correct" "$total_fails_broken"
		printf '  "pass_rate": "%s",\n  "lm_calls": 0,\n  "tokens": %s,\n  "items": [%s]\n}\n' \
			"$overall_pass_rate" "$candidate_tokens" "$items_array"
	} >"$score_json"
	printf 'score.sh: round %s complete; score.json written to %s\n' "$ROUND" "$score_json"
}
