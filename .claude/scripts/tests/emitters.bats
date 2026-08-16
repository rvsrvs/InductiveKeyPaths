#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/emitters/{claude,grok}.sh — the two wrappers over workflow-emit
# (HarnessRefactoring Rec J, step A3). What is asserted here is the *wrapper* contract:
# that each prints its host's dialect for the shipped spec, byte-for-byte equal to the
# committed golden; that a bad spec is a non-zero exit with the front end's diagnostics;
# and that usage errors are exit 2 rather than a half-written file.
#
# The printers themselves are covered by the package's own suite
# (`swift test --package-path .claude/WorkflowSpec`), which diffs the same goldens.

setup() {
    REPO="$(git rev-parse --show-toplevel)"
    EMITTERS="$REPO/.claude/emitters"
    SPEC="$REPO/.claude/workflows/issue-compliance-check.workflow.yaml"
    GOLDEN="$REPO/.claude/WorkflowSpec/Tests/golden/issue-compliance-check"
    TMP="$BATS_TEST_TMPDIR"
}

@test "claude.sh reproduces the committed JavaScript golden" {
    run "$BREW_BASH" "$EMITTERS/claude.sh" "$SPEC"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" > "$TMP/out.js"
    run diff "$TMP/out.js" "$GOLDEN.js"
    [ "$status" -eq 0 ]
}

@test "grok.sh reproduces the committed Rhai golden" {
    run "$BREW_BASH" "$EMITTERS/grok.sh" "$SPEC"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" > "$TMP/out.rhai"
    run diff "$TMP/out.rhai" "$GOLDEN.rhai"
    [ "$status" -eq 0 ]
}

@test "the generated header names the source, the emitter and the spec sha" {
    run "$BREW_BASH" "$EMITTERS/grok.sh" "$SPEC"
    [ "$status" -eq 0 ]
    [[ "${lines[0]}" == "// GENERATED FROM issue-compliance-check.workflow.yaml — DO NOT EDIT" ]]
    [[ "${lines[1]}" == *"emitter: grok.sh"* ]]
    [[ "${lines[1]}" == *"spec sha: "* ]]
}

@test "a spec that fails the front end is a non-zero exit, not a partial file" {
    sed 's/id: evaluate/id: eval-uate/' "$SPEC" > "$TMP/bad-id.yaml"
    run "$BREW_BASH" "$EMITTERS/claude.sh" "$TMP/bad-id.yaml"
    [ "$status" -ne 0 ]
    [[ "$output" == *"[A-Za-z_]"* ]]
}

@test "a missing spec is exit 2" {
    run "$BREW_BASH" "$EMITTERS/claude.sh" "$TMP/nope.workflow.yaml"
    [ "$status" -eq 2 ]
    [[ "$output" == *"spec not found"* ]]
}

@test "no spec at all is exit 2 with usage" {
    run "$BREW_BASH" "$EMITTERS/grok.sh"
    [ "$status" -eq 2 ]
    [[ "$output" == *"usage: grok.sh"* ]]
}
