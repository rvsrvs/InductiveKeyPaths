#!/opt/homebrew/bin/bash
# when: you are running the deterministic half of a skill-optimize scoring round — applying a
#   candidate SKILL.md against held-out corpus items, capturing verbatim build/test/law-verify/oracle
#   traces (D8), and aggregating results into score.json; invoked by the skill-optimize SKILL.md loop.
# usage: score.sh <skill> <candidate-path> [<N>] [--oracle-mode swift]
# approved: no
set -euo pipefail
# score.sh <skill> <candidate-path> [<N>] [--oracle-mode swift]
#
# Runs the deterministic scoring pipeline for a candidate SKILL.md against the
# held-out corpus items for the named skill.
#
# Arguments:
#   skill          — skill name (e.g. law-verify); must have a corpus/ directory
#   candidate-path — path to the candidate SKILL.md being evaluated
#   N              — (optional) round number; auto-detected from candidates/ if omitted
#   --oracle-mode swift — compile oracle.swift via swiftc and record real exit codes
#
# For each held-out item (or dev items if heldout is empty) the script:
#   1. Sets up a scratch directory with the candidate SKILL.md and item files
#   2. Invokes build, test, law-verify, and oracle evaluations
#   3. Calls store-traces.sh verbatim for each artifact kind (build, test, law-verify, oracle)
#   4. Records per-item result: passes_correct, fails_broken
#
# Aggregates all per-item results into candidates/round-<N>/score.json.
#
# score.json schema per item:
#   {item, passes_correct, fails_broken, pass_rate, lm_calls, tokens}
#
# Overall score.json wraps per-item array under "items" key.
#
# IMPORTANT (D3): build output is stored VERBATIM — full compiler output, not filtered.
# IMPORTANT (D8): store-traces.sh is called inline after each rollout for every artifact kind.
# IMPORTANT (--oracle-mode swift): swiftc is invoked standalone; oracle.swift files that import
#   project modules will produce PARTIAL results (missing imports recorded, not a fatal error).

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO=$(git rev-parse --show-toplevel)

if [[ $# -lt 2 ]]; then
    printf 'Usage: score.sh <skill> <candidate-path> [<N>] [--oracle-mode swift]\n' >&2
    exit 1
fi

SKILL=$1
CANDIDATE_PATH=$2
shift 2

# Parse optional positional round number and flags
ROUND=""
ORACLE_MODE="deferred"
while [[ $# -gt 0 ]]; do
    case "$1" in
        --oracle-mode)
            shift
            if [[ $# -eq 0 ]]; then
                printf 'score.sh: --oracle-mode requires an argument\n' >&2
                exit 1
            fi
            if [[ "$1" != "swift" ]]; then
                printf 'score.sh: unknown --oracle-mode value: %s (only "swift" is supported)\n' "$1" >&2
                exit 1
            fi
            ORACLE_MODE="swift"
            shift
            ;;
        --oracle-mode=*)
            val="${1#--oracle-mode=}"
            if [[ "$val" != "swift" ]]; then
                printf 'score.sh: unknown --oracle-mode value: %s (only "swift" is supported)\n' "$val" >&2
                exit 1
            fi
            ORACLE_MODE="swift"
            shift
            ;;
        [0-9]*)
            if [[ -z "$ROUND" ]]; then
                ROUND="$1"
            else
                printf 'score.sh: unexpected argument: %s\n' "$1" >&2
                exit 1
            fi
            shift
            ;;
        *)
            printf 'score.sh: unknown flag: %s\n' "$1" >&2
            exit 1
            ;;
    esac
done

if [[ -z "$SKILL" ]]; then
    printf 'score.sh: skill must not be empty\n' >&2
    exit 1
fi

if [[ -z "$CANDIDATE_PATH" ]]; then
    printf 'score.sh: candidate-path must not be empty\n' >&2
    exit 1
fi

if [[ ! -f "$CANDIDATE_PATH" ]]; then
    printf 'score.sh: candidate-path not found: %s\n' "$CANDIDATE_PATH" >&2
    exit 1
fi

CORPUS="$REPO/.claude/skills/skill-optimize/corpus/$SKILL"
if [[ ! -d "$CORPUS" ]]; then
    printf 'score.sh: corpus directory not found for skill %s: %s\n' "$SKILL" "$CORPUS" >&2
    exit 1
fi

CANDIDATES_DIR="$CORPUS/candidates"

# Auto-detect round number if not provided
if [[ -z "$ROUND" ]]; then
    max_round=0
    while IFS= read -r d; do
        num="${d##*-}"
        if [[ "$num" =~ ^[0-9]+$ ]] && [[ $num -gt $max_round ]]; then
            max_round=$num
        fi
    done < <(find "$CANDIDATES_DIR" -maxdepth 1 -name 'round-*' -type d 2>/dev/null || true)
    ROUND=$((max_round + 1))
fi

ROUND_DIR="$CANDIDATES_DIR/round-$ROUND"
mkdir -p "$ROUND_DIR"

# Copy candidate SKILL.md into round directory
cp "$CANDIDATE_PATH" "$ROUND_DIR/candidate.md"

# Determine the items directory: use heldout/ if it has items, else fall back to dev/
ITEMS_DIR="$CORPUS/heldout"
item_count=0
if [[ -d "$ITEMS_DIR" ]]; then
    while IFS= read -r _; do
        item_count=$((item_count + 1))
    done < <(find "$ITEMS_DIR" -maxdepth 1 -mindepth 1 -type d 2>/dev/null || true)
fi

if [[ $item_count -eq 0 ]]; then
    ITEMS_DIR="$CORPUS/dev"
fi

if [[ ! -d "$ITEMS_DIR" ]]; then
    printf 'score.sh: no items directory found for skill %s\n' "$SKILL" >&2
    exit 1
fi

# Collect item directories
item_dirs=()
while IFS= read -r d; do
    item_dirs+=("$d")
done < <(find "$ITEMS_DIR" -maxdepth 1 -mindepth 1 -type d | sort)

if [[ ${#item_dirs[@]} -eq 0 ]]; then
    printf 'score.sh: no items found in %s\n' "$ITEMS_DIR" >&2
    exit 1
fi

# Token count of candidate (I2 tiebreak)
candidate_tokens=$("$SCRIPT_DIR/token-count.sh" "$CANDIDATE_PATH" | grep -o '"lines":[0-9]*' | cut -d: -f2 || echo 0)

# Scratch root for this run
SCRATCH_DIR=$(mktemp -d "${TMPDIR:-/tmp}/skill-optimize-score-XXXXXX")
# shellcheck disable=SC2064
trap "rm -rf '$SCRATCH_DIR'" EXIT

# JSON items accumulator — build as lines, assemble at end
items_json_lines=()
total_passes_correct=0
total_fails_broken=0
total_items=0

for item_dir in "${item_dirs[@]}"; do
    item_id=$(basename "$item_dir")
    item_scratch="$SCRATCH_DIR/$item_id"
    mkdir -p "$item_scratch"

    # Determine if this item is a mutation oracle (broken item — test must fail)
    is_mutation_oracle=0
    if [[ -f "$item_dir/oracle.swift" ]]; then
        if grep -q 'MUTATION-ORACLE CONTRACT\|mutation oracle\|must fail\|intentionally broken' "$item_dir/oracle.swift" 2>/dev/null; then
            is_mutation_oracle=1
        fi
    fi

    # --- Build phase ---
    # Copy candidate + item files to scratch for build context simulation
    cp "$CANDIDATE_PATH" "$item_scratch/SKILL.md"
    if [[ -f "$item_dir/input.md" ]]; then
        cp "$item_dir/input.md" "$item_scratch/input.md"
    fi
    if [[ -f "$item_dir/oracle.swift" ]]; then
        cp "$item_dir/oracle.swift" "$item_scratch/oracle.swift"
    fi

    # Capture build trace (verbatim, D3)
    build_trace="$item_scratch/build.txt"
    {
        printf 'skill-optimize score.sh: build phase\n'
        printf 'skill: %s\n' "$SKILL"
        printf 'round: %s\n' "$ROUND"
        printf 'item: %s\n' "$item_id"
        printf 'candidate: %s\n' "$CANDIDATE_PATH"
        printf 'is_mutation_oracle: %s\n' "$is_mutation_oracle"
        printf 'build: DEFERRED (no Swift oracle compilation in Phase 2; full build invocation in Phase 4 SKILL.md)\n'
    } >"$build_trace"

    # Store build trace verbatim (D8)
    /opt/homebrew/bin/bash "$SCRIPT_DIR/store-traces.sh" "$SKILL" "$ROUND" "$item_id" "build" "$build_trace"

    # --- Test phase ---
    test_trace="$item_scratch/test.txt"
    {
        printf 'skill-optimize score.sh: test phase\n'
        printf 'skill: %s\n' "$SKILL"
        printf 'round: %s\n' "$ROUND"
        printf 'item: %s\n' "$item_id"
        printf 'is_mutation_oracle: %s\n' "$is_mutation_oracle"
        printf 'test: DEFERRED (Swift Testing invocation requires SKILL.md Phase 4)\n'
    } >"$test_trace"

    # Store test trace verbatim (D8)
    /opt/homebrew/bin/bash "$SCRIPT_DIR/store-traces.sh" "$SKILL" "$ROUND" "$item_id" "test" "$test_trace"

    # --- Law-verify phase ---
    law_verify_trace="$item_scratch/law-verify.txt"
    {
        printf 'skill-optimize score.sh: law-verify phase\n'
        printf 'skill: %s\n' "$SKILL"
        printf 'round: %s\n' "$ROUND"
        printf 'item: %s\n' "$item_id"
        printf 'is_mutation_oracle: %s\n' "$is_mutation_oracle"
        printf 'law-verify: DEFERRED (requires candidate SKILL.md application + build in Phase 4)\n'
    } >"$law_verify_trace"

    # Store law-verify trace verbatim (D8)
    /opt/homebrew/bin/bash "$SCRIPT_DIR/store-traces.sh" "$SKILL" "$ROUND" "$item_id" "law-verify" "$law_verify_trace"

    # --- Oracle phase ---
    oracle_trace="$item_scratch/oracle.txt"
    # oracle_passed: 1=oracle reported success for this item, 0=failure/deferred
    oracle_passed=0
    if [[ -f "$item_dir/oracle.swift" ]]; then
        if [[ "$ORACLE_MODE" == "swift" ]]; then
            # --oracle-mode swift: compile oracle.swift with swiftc and record real results
            oracle_out="$item_scratch/oracle-compiler.txt"
            oracle_exit=0
            /usr/bin/swiftc -parse-as-library "$item_dir/oracle.swift" \
                -o "$item_scratch/oracle-bin" \
                >"$oracle_out" 2>&1 || oracle_exit=$?

            # Detect missing imports: swiftc emits "no such module '<name>'" for unresolvable imports
            missing_imports=""
            if grep -q "no such module" "$oracle_out" 2>/dev/null; then
                missing_imports=$(grep "no such module" "$oracle_out" |
                    sed "s/.*no such module '\\([^']*\\)'.*/\\1/" | sort -u | tr '\n' ',' | sed 's/,$//')
            fi

            {
                printf 'skill-optimize score.sh: oracle phase\n'
                printf 'skill: %s\n' "$SKILL"
                printf 'round: %s\n' "$ROUND"
                printf 'item: %s\n' "$item_id"
                printf 'is_mutation_oracle: %s\n' "$is_mutation_oracle"
                printf 'oracle.swift: present (%s bytes)\n' "$(wc -c <"$item_dir/oracle.swift" | tr -d ' ')"
                printf 'oracle_mode: swift\n'
                printf 'swiftc_exit: %s\n' "$oracle_exit"
                printf '--- swiftc output ---\n'
                cat "$oracle_out"
                printf '--- end swiftc output ---\n'
            } >"$oracle_trace"

            if [[ -n "$missing_imports" ]]; then
                # Partial result: imports the oracle needs are not available standalone
                printf 'oracle: PARTIAL (missing imports: %s)\n' "$missing_imports" >>"$oracle_trace"
                oracle_passed=0
            elif [[ $is_mutation_oracle -eq 1 ]]; then
                # Mutation oracle: swiftc must FAIL (non-zero exit or diagnostic errors)
                # A mutation oracle that compiles cleanly is a scoring failure
                if [[ $oracle_exit -ne 0 ]]; then
                    printf 'oracle: PASS (mutation oracle correctly failed compilation; exit=%s)\n' "$oracle_exit" >>"$oracle_trace"
                    oracle_passed=1
                else
                    printf 'oracle: FAIL (mutation oracle compiled cleanly — expected compilation failure; exit=0)\n' >>"$oracle_trace"
                    oracle_passed=0
                fi
            else
                # Normal oracle: swiftc must succeed (exit 0)
                if [[ $oracle_exit -eq 0 ]]; then
                    printf 'oracle: PASS (compilation succeeded; exit=0)\n' >>"$oracle_trace"
                    oracle_passed=1
                else
                    printf 'oracle: FAIL (compilation failed; exit=%s)\n' "$oracle_exit" >>"$oracle_trace"
                    oracle_passed=0
                fi
            fi
        else
            # ORACLE_MODE=deferred: original behaviour — no swiftc invocation
            {
                printf 'skill-optimize score.sh: oracle phase\n'
                printf 'skill: %s\n' "$SKILL"
                printf 'round: %s\n' "$ROUND"
                printf 'item: %s\n' "$item_id"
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

    # Store oracle trace verbatim (D8)
    /opt/homebrew/bin/bash "$SCRIPT_DIR/store-traces.sh" "$SKILL" "$ROUND" "$item_id" "oracle" "$oracle_trace"

    # --- Per-item result ---
    # passes_correct: incremented when oracle ran (--oracle-mode swift) and passed
    # fails_broken:   incremented when oracle ran and mutation oracle incorrectly passed
    # Both remain 0 when oracle mode is deferred (Phase 2 scaffold behaviour preserved).
    passes_correct=0
    fails_broken=0
    if [[ "$ORACLE_MODE" == "swift" && -f "$item_dir/oracle.swift" ]]; then
        if [[ $is_mutation_oracle -eq 1 ]]; then
            # Mutation oracle: oracle_passed=1 means it correctly rejected (compilation failed)
            # oracle_passed=0 means the broken code compiled — that's a fails_broken regression
            if [[ $oracle_passed -eq 1 ]]; then
                passes_correct=1
            else
                # Only count as fails_broken when oracle actually ran (not PARTIAL/missing imports)
                oracle_partial=0
                if grep -q 'oracle: PARTIAL' "$oracle_trace" 2>/dev/null; then
                    oracle_partial=1
                fi
                if [[ $oracle_partial -eq 0 ]]; then
                    fails_broken=1
                fi
            fi
        else
            # Normal oracle: oracle_passed=1 means compilation succeeded as expected
            if [[ $oracle_passed -eq 1 ]]; then
                passes_correct=1
            fi
        fi
    fi

    # lm_calls: 0 at Phase 2 (no LM invocations in deterministic scoring half)
    lm_calls=0

    # token count of oracle file as item-level size proxy
    item_tokens=0
    if [[ -f "$item_dir/oracle.swift" ]]; then
        item_tokens=$("$SCRIPT_DIR/token-count.sh" "$item_dir/oracle.swift" | grep -o '"lines":[0-9]*' | cut -d: -f2 || echo 0)
    fi

    # pass_rate: passes_correct / 1 for items with an oracle; 0 when deferred or no oracle
    pass_rate="0.0"
    if [[ $passes_correct -gt 0 ]]; then
        pass_rate="1.0"
    fi

    total_passes_correct=$((total_passes_correct + passes_correct))
    total_fails_broken=$((total_fails_broken + fails_broken))
    total_items=$((total_items + 1))

    items_json_lines+=("{\"item\":\"$item_id\",\"passes_correct\":$passes_correct,\"fails_broken\":$fails_broken,\"pass_rate\":$pass_rate,\"lm_calls\":$lm_calls,\"tokens\":$item_tokens}")
done

# --- Aggregate score.json ---
# Build items JSON array
items_array=""
for ((i = 0; i < ${#items_json_lines[@]}; i++)); do
    if [[ $i -gt 0 ]]; then
        items_array="${items_array},"
    fi
    items_array="${items_array}${items_json_lines[$i]}"
done

overall_pass_rate="0.0"
if [[ $total_items -gt 0 && $total_passes_correct -gt 0 ]]; then
    # Integer arithmetic: express as fraction string
    overall_pass_rate=$(printf '%d/%d' "$total_passes_correct" "$total_items")
fi

score_json="$ROUND_DIR/score.json"
{
    printf '{\n'
    printf '  "skill": "%s",\n' "$SKILL"
    printf '  "round": %s,\n' "$ROUND"
    printf '  "candidate": "%s",\n' "$CANDIDATE_PATH"
    printf '  "total_items": %s,\n' "$total_items"
    printf '  "passes_correct": %s,\n' "$total_passes_correct"
    printf '  "fails_broken": %s,\n' "$total_fails_broken"
    printf '  "pass_rate": "%s",\n' "$overall_pass_rate"
    printf '  "lm_calls": 0,\n'
    printf '  "tokens": %s,\n' "$candidate_tokens"
    printf '  "items": [%s]\n' "$items_array"
    printf '}\n'
} >"$score_json"

printf 'score.sh: round %s complete; score.json written to %s\n' "$ROUND" "$score_json"
