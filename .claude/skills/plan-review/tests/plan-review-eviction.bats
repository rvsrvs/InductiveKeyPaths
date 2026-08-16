#!/usr/bin/env bats
#
# Tests for the three plan-review evictions (B10, A5): the flatten/dedupe/cap that decides which
# Must-fix findings cost a verify agent, the join that applies the verify verdicts back to the
# finding set, and the actionability gate over design concerns.
#
# Hermetic by construction — all three read JSON on stdin and write JSON on stdout. What the
# suite pins is the arithmetic the workflow used to do in JavaScript, plus the one behaviour
# change: the verdict-to-finding join is by key, not by position.

setup() {
    BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
    SCRIPTS="$(cd "$BATS_TEST_DIRNAME/../scripts" && pwd)"
    FINDINGS="$SCRIPTS/plan-review-findings.sh"
    ADJUST="$SCRIPTS/plan-review-adjust.sh"
    GATE="$SCRIPTS/plan-review-gate.sh"
    CONTEXT="$SCRIPTS/plan-review-context.sh"
}

# ─── plan-review-context.sh ──────────────────────────────────────────────────

@test "context lists every dimension brief and carries the preamble verbatim" {
    run "$BREW_BASH" "$CONTEXT"
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.dimensionCount')" -ge 6 ]
    [ "$(printf '%s' "$output" | yq '[.dimensions[] | select(. == "structure")] | length')" = "1" ]
    # The preamble is a file read, not a summary: its hard rule must survive intact.
    printf '%s' "$output" | yq '.preamble' | grep -q 'NEVER bare-invoke'
}

@test "context names dimensions by file stem, never with the .md suffix" {
    run "$BREW_BASH" "$CONTEXT"
    [ "$status" -eq 0 ]
    ! printf '%s' "$output" | yq '.dimensions | join(",")' | grep -q '\.md'
}

# ─── plan-review-findings.sh ─────────────────────────────────────────────────

@test "findings flattens every dimension's results and counts them all" {
    run "$BREW_BASH" "$FINDINGS" <<'JSON'
[{"findings":[{"priority":"Must fix","item":"A","location":"L1"},
              {"priority":"Should fix","item":"B","location":"L2"}]},
 {"findings":[{"priority":"Informational","item":"C","location":"L3"}]}]
JSON
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.allCount')" = "3" ]
    [ "$(printf '%s' "$output" | yq '.mustFixCount')" = "1" ]
}

@test "findings dedupes Must-fix by item and location, case-insensitively" {
    run "$BREW_BASH" "$FINDINGS" <<'JSON'
[{"findings":[{"priority":"Must fix","item":"Same thing","location":"Phase 2"}]},
 {"findings":[{"priority":"Must fix","item":"same THING","location":"phase 2"}]}]
JSON
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.dedupedCount')" = "1" ]
    # Deduping must not lose the finding from the full set — the synthesizer still sees both.
    [ "$(printf '%s' "$output" | yq '.allCount')" = "2" ]
}

@test "findings keeps only Must-fix for the verify pass" {
    run "$BREW_BASH" "$FINDINGS" <<'JSON'
[{"findings":[{"priority":"Should fix","item":"A","location":"L1"},
              {"priority":"Informational","item":"B","location":"L2"}]}]
JSON
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.mustFixCount')" = "0" ]
    [ "$(printf '%s' "$output" | yq '.capped')" = "false" ]
}

@test "findings caps the verify fan-out and says it capped" {
    run "$BREW_BASH" "$FINDINGS" --max 2 <<'JSON'
[{"findings":[{"priority":"Must fix","item":"A","location":"L1"},
              {"priority":"Must fix","item":"B","location":"L2"},
              {"priority":"Must fix","item":"C","location":"L3"}]}]
JSON
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.mustFixCount')" = "2" ]
    [ "$(printf '%s' "$output" | yq '.dedupedCount')" = "3" ]
    [ "$(printf '%s' "$output" | yq '.capped')" = "true" ]
}

@test "findings survives a null in the fan-out results and an empty payload" {
    run "$BREW_BASH" "$FINDINGS" <<'JSON'
[null,{"findings":[{"priority":"Must fix","item":"A","location":"L1"}]}]
JSON
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.allCount')" = "1" ]

    run "$BREW_BASH" "$FINDINGS" <<<''
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.allCount')" = "0" ]
}

@test "findings rejects a non-numeric cap and an unknown argument" {
    run "$BREW_BASH" "$FINDINGS" --max twelve <<<'[]'
    [ "$status" -eq 1 ]
    run "$BREW_BASH" "$FINDINGS" --nope <<<'[]'
    [ "$status" -eq 1 ]
}

# ─── plan-review-adjust.sh ───────────────────────────────────────────────────

@test "adjust drops a refuted Must-fix rated drop" {
    run "$BREW_BASH" "$ADJUST" <<'JSON'
{"findings":[{"priority":"Must fix","item":"A","location":"L1"}],
 "verdicts":[{"refuted":true,"revisedPriority":"drop","item":"A","location":"L1"}]}
JSON
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.count')" = "0" ]
    [ "$(printf '%s' "$output" | yq '.heuristicVerdict')" = "Ready to implement" ]
}

@test "adjust re-prices a refuted Must-fix and leaves a confirmed one alone" {
    run "$BREW_BASH" "$ADJUST" <<'JSON'
{"findings":[{"priority":"Must fix","item":"A","location":"L1"},
             {"priority":"Must fix","item":"B","location":"L2"}],
 "verdicts":[{"refuted":true,"revisedPriority":"Informational","item":"A","location":"L1"},
             {"refuted":false,"revisedPriority":"Must fix","item":"B","location":"L2"}]}
JSON
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.findings[0].priority')" = "Informational" ]
    [ "$(printf '%s' "$output" | yq '.findings[1].priority')" = "Must fix" ]
}

@test "adjust joins verdict to finding by key, not by position" {
    # The verdicts arrive in the opposite order to the findings — which is exactly what a
    # fan-out does when one agent returns null and is filtered out.
    run "$BREW_BASH" "$ADJUST" <<'JSON'
{"findings":[{"priority":"Must fix","item":"A","location":"L1"},
             {"priority":"Must fix","item":"B","location":"L2"}],
 "verdicts":[{"refuted":true,"revisedPriority":"drop","item":"B","location":"L2"}]}
JSON
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.count')" = "1" ]
    [ "$(printf '%s' "$output" | yq '.findings[0].item')" = "A" ]
}

@test "adjust never touches a finding that is not Must fix" {
    run "$BREW_BASH" "$ADJUST" <<'JSON'
{"findings":[{"priority":"Should fix","item":"A","location":"L1"}],
 "verdicts":[{"refuted":true,"revisedPriority":"drop","item":"A","location":"L1"}]}
JSON
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.findings[0].priority')" = "Should fix" ]
}

@test "adjust reports Ready only when nothing actionable is left" {
    run "$BREW_BASH" "$ADJUST" <<'JSON'
{"findings":[{"priority":"Informational","item":"A","location":"L1"}],"verdicts":[]}
JSON
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.heuristicVerdict')" = "Ready to implement" ]

    run "$BREW_BASH" "$ADJUST" <<'JSON'
{"findings":[{"priority":"Should fix","item":"A","location":"L1"}],"verdicts":[]}
JSON
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.heuristicVerdict')" = "Needs fixes before implementation" ]
}

@test "adjust refuses an empty payload and any argument" {
    run "$BREW_BASH" "$ADJUST" <<<''
    [ "$status" -eq 1 ]
    run "$BREW_BASH" "$ADJUST" --nope <<<'{}'
    [ "$status" -eq 1 ]
}

# ─── plan-review-gate.sh ─────────────────────────────────────────────────────

@test "gate promotes a concern missing any actionability field" {
    for empty in owner resolutionPath deferHorizon; do
        payload="$(EMPTY="$empty" yq -n -o=json '
            .verdict = "Ready to implement" | .findings = []
            | .designConcerns = [{"item":"X","rationale":"r","owner":"o",
                                  "resolutionPath":"p","deferHorizon":"open"}]
            | .designConcerns[0][strenv(EMPTY)] = ""')"
        run "$BREW_BASH" "$GATE" <<<"$payload"
        [ "$status" -eq 0 ]
        [ "$(printf '%s' "$output" | yq '.promotedCount')" = "1" ]
        [ "$(printf '%s' "$output" | yq '.designConcerns | length')" = "0" ]
        [ "$(printf '%s' "$output" | yq '.verdict')" = "Needs fixes before implementation" ]
    done
}

@test "gate leaves a fully actionable concern filed and the verdict alone" {
    run "$BREW_BASH" "$GATE" <<'JSON'
{"verdict":"Ready to implement","findings":[],
 "designConcerns":[{"item":"Y","rationale":"r","owner":"me","resolutionPath":"p","deferHorizon":"open"}]}
JSON
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.promoted')" = "false" ]
    [ "$(printf '%s' "$output" | yq '.verdict')" = "Ready to implement" ]
    [ "$(printf '%s' "$output" | yq '.designConcerns | length')" = "1" ]
}

@test "gate names the promoted concern in the finding it files" {
    run "$BREW_BASH" "$GATE" <<'JSON'
{"verdict":"Needs revision","findings":[{"priority":"Must fix","item":"pre-existing","location":"L"}],
 "designConcerns":[{"item":"the sequencing gap","rationale":"r","owner":"","resolutionPath":"","deferHorizon":""}]}
JSON
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.findings | length')" = "2" ]
    printf '%s' "$output" | yq '.findings[1].item' | grep -q 'the sequencing gap'
    [ "$(printf '%s' "$output" | yq '.findings[1].location')" = "plan-review: actionability gate" ]
    # A verdict that was never "Ready to implement" is not rewritten by the gate.
    [ "$(printf '%s' "$output" | yq '.verdict')" = "Needs revision" ]
}

@test "gate refuses an empty payload and any argument" {
    run "$BREW_BASH" "$GATE" <<<''
    [ "$status" -eq 1 ]
    run "$BREW_BASH" "$GATE" --nope <<<'{}'
    [ "$status" -eq 1 ]
}
