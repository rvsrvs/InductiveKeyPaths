#!/opt/homebrew/bin/bash
# when: you have a list of failing tests from RunAllTests and want to verify they are all
#   explicitly plan-sanctioned via an <!-- expected-test-failures: --> annotation for the given
#   phase — use this instead of asking an LLM to judge which test failures are plan-approved.
# usage: check-expected-test-failures.sh PLAN_FILE PHASE_NUM < failing_test_ids.txt
# approved: yes
set -euo pipefail

PLAN_FILE="${1?Usage: $0 PLAN_FILE PHASE_NUM}"
PHASE_NUM="${2?Usage: $0 PLAN_FILE PHASE_NUM}"

if [[ ! -f "$PLAN_FILE" ]]; then
    printf 'ERROR: plan file not found: %s\n' "$PLAN_FILE" >&2
    exit 2
fi

# Read failing test IDs from stdin (one per line).
FAILING_TESTS=()
while IFS= read -r line; do
    line="${line#"${line%%[![:space:]]*}"}" # ltrim
    [[ -n "$line" ]] && FAILING_TESTS+=("$line")
done

# No failures → trivially pass.
if [[ ${#FAILING_TESTS[@]} -eq 0 ]]; then
    printf 'ok: no failing tests\n'
    exit 0
fi

# Locate the start line of the target phase section.
# Handles both bare-numeric headings ("## Phase 3") and backtick-wrapped headings
# ("## Phase `phase-3`") produced by plan-project.sh.
PHASE_PAT=$(printf '^## Phase (`phase-%s`|%s)([[:space:]]|$)' "${PHASE_NUM}" "${PHASE_NUM}")
PHASE_START=$(grep -nE "$PHASE_PAT" "$PLAN_FILE" | head -1 | cut -d: -f1 || true)
if [[ -z "$PHASE_START" ]]; then
    printf 'ERROR: Phase %s not found in %s — all %d failure(s) are unexpected\n' \
        "$PHASE_NUM" "$PLAN_FILE" "${#FAILING_TESTS[@]}" >&2
    for t in "${FAILING_TESTS[@]}"; do printf '  UNEXPECTED: %s\n' "$t" >&2; done
    exit 1
fi

# Find where the next phase begins (or fall back to end of file).
# Matches both bare-numeric and backtick-wrapped phase headings.
TOTAL_LINES=$(wc -l < "$PLAN_FILE")
NEXT_PHASE=$(awk "NR>${PHASE_START} && /^## Phase / { print NR; exit }" "$PLAN_FILE" || true)
PHASE_END="${NEXT_PHASE:-$TOTAL_LINES}"

# Extract expected-test-failures annotation from the phase section.
# Supports single-line and multi-line forms:
#   Single:  <!-- expected-test-failures: Target/Test1() Target/Test2() -->
#   Multi:   <!-- expected-test-failures:
#                Target/Test1()
#                Target/Test2()
#            -->
EXPECTED_ANNOTATION=$(
    sed -n "${PHASE_START},${PHASE_END}p" "$PLAN_FILE" \
    | awk '
        /<!-- expected-test-failures:/, /-->/ {
            gsub(/<!--[[:space:]]*expected-test-failures:[[:space:]]*/, "")
            gsub(/-->[[:space:]]*$/, "")
            gsub(/,/, " ")
            print
        }
    ' \
    || true
)

if [[ -z "$(printf '%s' "$EXPECTED_ANNOTATION" | tr -d '[:space:]')" ]]; then
    printf 'ERROR: Phase %s has no <!-- expected-test-failures: --> annotation in %s\n' \
        "$PHASE_NUM" "$PLAN_FILE" >&2
    printf 'All %d failure(s) are unexpected (add the annotation to sanction them):\n' \
        "${#FAILING_TESTS[@]}" >&2
    for t in "${FAILING_TESTS[@]}"; do printf '  UNEXPECTED: %s\n' "$t" >&2; done
    exit 1
fi

# Build a lookup set from the annotation (handles space/comma separation).
declare -A EXPECTED_SET
while IFS= read -r entry; do
    entry="${entry#"${entry%%[![:space:]]*}"}" # ltrim
    entry="${entry%"${entry##*[![:space:]]}"}" # rtrim
    [[ -n "$entry" ]] && EXPECTED_SET["$entry"]=1
done < <(printf '%s\n' $EXPECTED_ANNOTATION)

# Partition failing tests into expected vs unexpected.
UNEXPECTED=()
EXPECTED_MATCHED=()
for t in "${FAILING_TESTS[@]}"; do
    if [[ -n "${EXPECTED_SET[$t]+_}" ]]; then
        EXPECTED_MATCHED+=("$t")
    else
        UNEXPECTED+=("$t")
    fi
done

if [[ ${#UNEXPECTED[@]} -gt 0 ]]; then
    printf 'FAIL: %d unexpected test failure(s) in Phase %s of %s:\n' \
        "${#UNEXPECTED[@]}" "$PHASE_NUM" "$(basename "$PLAN_FILE")" >&2
    for t in "${UNEXPECTED[@]}"; do printf '  UNEXPECTED: %s\n' "$t" >&2; done
    if [[ ${#EXPECTED_MATCHED[@]} -gt 0 ]]; then
        printf '%d plan-sanctioned failure(s) also present:\n' "${#EXPECTED_MATCHED[@]}" >&2
        for t in "${EXPECTED_MATCHED[@]}"; do printf '  expected: %s\n' "$t" >&2; done
    fi
    exit 1
fi

printf 'ok: all %d test failure(s) are plan-sanctioned for Phase %s\n' \
    "${#FAILING_TESTS[@]}" "$PHASE_NUM"
for t in "${FAILING_TESTS[@]}"; do printf '  expected: %s\n' "$t"; done
exit 0
