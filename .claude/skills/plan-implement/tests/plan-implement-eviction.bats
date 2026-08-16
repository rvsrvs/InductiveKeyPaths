#!/usr/bin/env bats
#
# Tests for the two plan-implement evictions (B10, A5): the remaining-phase computation that used
# to be a regex, a Set and a dotted-ordinal comparator in JavaScript, and the three-gate runner
# that used to be three agents asked to read an exit status.

setup() {
    BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
    SCRIPTS="$(cd "$BATS_TEST_DIRNAME/../scripts" && pwd)"
    REMAINING="$SCRIPTS/plan-implement-remaining.sh"
    GATES="$SCRIPTS/plan-implement-gates.sh"
    STUB="$BATS_TEST_TMPDIR/bin"
    CALLS="$BATS_TEST_TMPDIR/calls.log"
    FAIL="$BATS_TEST_TMPDIR/fail"
    mkdir -p "$STUB"
    # Each gate answers with its own KEY=value line and fails only when the test says so.
    cat >"$STUB/harness" <<STUBSH
#!/usr/bin/env bash
printf '%s\n' "\$*" >>"$CALLS"
case "\$2" in
    phase-commit-recovery.sh) echo "RECOVERY=SKIPPED"; exit 0 ;;
    phase-commit-gate.sh)
        if [[ -f "$FAIL" ]] && grep -qx commit "$FAIL"; then echo "COMMIT=MISSING"; exit 1; fi
        echo "COMMIT=abc1234"; exit 0 ;;
    phase-checklist-gate.sh)
        if [[ -f "$FAIL" ]] && grep -qx checklist "$FAIL"; then
            printf 'COMPLETE=no\nINCOMPLETE_ITEM=- [ ] a thing\n'; exit 1
        fi
        echo "COMPLETE=yes"; exit 0 ;;
esac
exit 1
STUBSH
    chmod +x "$STUB/harness"
    PATH="$STUB:$PATH"
    : >"$CALLS"
}

# ─── plan-implement-remaining.sh ─────────────────────────────────────────────

@test "remaining subtracts the completed phases" {
    run "$BREW_BASH" "$REMAINING" <<'JSON'
{"completedPhases":["0","1"],
 "phases":[{"id":"0","title":"House","isFinal":false},
           {"id":"1","title":"One","isFinal":false},
           {"id":"2","title":"Two","isFinal":false}]}
JSON
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.remainingCount')" = "1" ]
    [ "$(printf '%s' "$output" | yq '.remaining[0].id')" = "2" ]
}

@test "remaining normalizes both spellings the two agents produce" {
    # "phase-0" from a date-slug plan's headers; "2.12/1" from a plan-qualified ledger id.
    run "$BREW_BASH" "$REMAINING" <<'JSON'
{"completedPhases":["phase-0","2.12/1"],
 "phases":[{"id":"phase-0","title":"House","isFinal":false},
           {"id":"1","title":"One","isFinal":false},
           {"id":"2","title":"Two","isFinal":false}]}
JSON
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.ids')" = "2" ]
}

@test "remaining orders dotted ordinals numerically, not lexically" {
    run "$BREW_BASH" "$REMAINING" --end-phase 2.10 <<'JSON'
{"completedPhases":[],
 "phases":[{"id":"2.1","title":"a","isFinal":false},
           {"id":"2.9","title":"b","isFinal":false},
           {"id":"2.10","title":"c","isFinal":false},
           {"id":"3","title":"d","isFinal":true}]}
JSON
    [ "$status" -eq 0 ]
    # 2.9 < 2.10 numerically; lexically it is not, which is the bug this replaces.
    [ "$(printf '%s' "$output" | yq '.ids')" = "2.1, 2.9, 2.10" ]
}

@test "remaining stops at --end-phase inclusively" {
    run "$BREW_BASH" "$REMAINING" --end-phase 1 <<'JSON'
{"completedPhases":[],
 "phases":[{"id":"1","title":"a","isFinal":false},{"id":"2","title":"b","isFinal":false}]}
JSON
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.ids')" = "1" ]
}

@test "remaining reports whether the final phase is in the run" {
    run "$BREW_BASH" "$REMAINING" <<'JSON'
{"completedPhases":[],
 "phases":[{"id":"1","title":"a","isFinal":false},{"id":"2","title":"Commit & Tag","isFinal":true}]}
JSON
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.lastIsFinal')" = "true" ]

    run "$BREW_BASH" "$REMAINING" --end-phase 1 <<'JSON'
{"completedPhases":[],
 "phases":[{"id":"1","title":"a","isFinal":false},{"id":"2","title":"Commit & Tag","isFinal":true}]}
JSON
    [ "$(printf '%s' "$output" | yq '.lastIsFinal')" = "false" ]
}

@test "remaining returns zero when every phase is complete" {
    run "$BREW_BASH" "$REMAINING" <<'JSON'
{"completedPhases":["1"],"phases":[{"id":"1","title":"a","isFinal":true}]}
JSON
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.remainingCount')" = "0" ]
    [ "$(printf '%s' "$output" | yq '.lastIsFinal')" = "false" ]
}

@test "remaining refuses an empty payload and an unknown argument" {
    run "$BREW_BASH" "$REMAINING" <<<''
    [ "$status" -eq 1 ]
    run "$BREW_BASH" "$REMAINING" --nope <<<'{}'
    [ "$status" -eq 1 ]
}

# ─── plan-implement-gates.sh ─────────────────────────────────────────────────

@test "gates run recovery first, then both gates, and pass" {
    run "$BREW_BASH" "$GATES" --plan p --phase 2 --plan-file plans/p.md
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.passed')" = "true" ]
    [ "$(printf '%s' "$output" | yq '.failedGate')" = "" ]
    [ "$(head -1 "$CALLS")" = "exec phase-commit-recovery.sh p 2" ]
    printf '%s' "$output" | yq '.recovery' | grep -q 'RECOVERY=SKIPPED'
    printf '%s' "$output" | yq '.commitOutput' | grep -q 'COMMIT=abc1234'
}

@test "gates report the commit gate's failure and do not run the checklist gate" {
    printf 'commit\n' >"$FAIL"
    run "$BREW_BASH" "$GATES" --plan p --phase 2 --plan-file plans/p.md
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.passed')" = "false" ]
    [ "$(printf '%s' "$output" | yq '.failedGate')" = "commit" ]
    printf '%s' "$output" | yq '.output' | grep -q 'COMMIT=MISSING'
    ! grep -q 'phase-checklist-gate' "$CALLS"
}

@test "gates report the checklist gate's failure with its incomplete item" {
    printf 'checklist\n' >"$FAIL"
    run "$BREW_BASH" "$GATES" --plan p --phase 2 --plan-file plans/p.md
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.passed')" = "false" ]
    [ "$(printf '%s' "$output" | yq '.failedGate')" = "checklist" ]
    [ "$(printf '%s' "$output" | yq '.commitPassed')" = "true" ]
    printf '%s' "$output" | yq '.output' | grep -q 'INCOMPLETE_ITEM'
}

@test "gates require all three arguments and reject an unknown one" {
    run "$BREW_BASH" "$GATES" --plan p --phase 2
    [ "$status" -eq 1 ]
    run "$BREW_BASH" "$GATES" --plan p --phase 2 --plan-file plans/p.md --nope
    [ "$status" -eq 1 ]
}
