#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/spec-gate.sh — the blocking validation gate for workflow
# specs. Asserts that the shipped spec validates, that the two deliberately broken
# forms the A2 step page names are rejected (a misspelled `kind`, a hyphenated step id),
# that Rec H's lexical rule about unquoted ${…} is enforced, and that an empty file set
# is a no-op pass.
#
# The gate's own accept/reject corpus for the expression grammar lives in
# `workflow-emit --selftest`, which the last test here runs.

setup() {
    REPO="$(git rev-parse --show-toplevel)"
    SCRIPT="$REPO/.claude/scripts/spec-gate.sh"
    SPEC="$REPO/.claude/workflows/issue-compliance-check.workflow.yaml"
    TMP="$BATS_TEST_TMPDIR"
}

@test "the shipped spec validates" {
    run "$BREW_BASH" "$SCRIPT" "$SPEC"
    [ "$status" -eq 0 ]
    [[ "$output" == *"ok: "* ]]
}

@test "a misspelled kind is rejected (schema)" {
    sed 's/kind: script/kind: sriptc/' "$SPEC" > "$TMP/bad-kind.yaml"
    run "$BREW_BASH" "$SCRIPT" "$TMP/bad-kind.yaml"
    [ "$status" -ne 0 ]
    [[ "$output" == *"schema"* ]]
}

@test "a hyphenated step id is rejected (Rec H production 25)" {
    sed 's/id: evaluate/id: eval-uate/' "$SPEC" > "$TMP/bad-id.yaml"
    run "$BREW_BASH" "$SCRIPT" "$TMP/bad-id.yaml"
    [ "$status" -ne 0 ]
    [[ "$output" == *"[A-Za-z_]"* ]]
}

@test "an unquoted plain scalar carrying an interpolation is rejected (lexical rule)" {
    # Match the whole `run:` line rather than its current text: A3 added shell quoting inside it,
    # and the rule under test is about the YAML scalar style, not about what the command says.
    sed 's|^    run: .*|    run: scripts/issue-compliance-eval.sh ${args.bugId}|' \
        "$SPEC" > "$TMP/plain.yaml"
    run "$BREW_BASH" "$SCRIPT" "$TMP/plain.yaml"
    [ "$status" -ne 0 ]
    [[ "$output" == *"lexical"* ]]
}

@test "an expression outside the closed operator set is rejected (grammar)" {
    sed "s/\${evaluate.reason}/\${length(evaluate.reason)}/" "$SPEC" > "$TMP/call.yaml"
    run "$BREW_BASH" "$SCRIPT" "$TMP/call.yaml"
    [ "$status" -ne 0 ]
    [[ "$output" == *"grammar"* ]]
}

@test "one bad spec among several fails the whole gate" {
    sed 's/kind: script/kind: sriptc/' "$SPEC" > "$TMP/bad2.yaml"
    run "$BREW_BASH" "$SCRIPT" "$SPEC" "$TMP/bad2.yaml"
    [ "$status" -ne 0 ]
}

@test "empty file set is a no-op pass" {
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
}

@test "the front end's own accept/reject corpus passes" {
    run swift run --quiet --package-path "$REPO/.claude/WorkflowSpec" workflow-emit \
        --selftest --schema "$REPO/.claude/schemas/workflow.json"
    [ "$status" -eq 0 ]
    [[ "$output" == *"ok: "* ]]
}
