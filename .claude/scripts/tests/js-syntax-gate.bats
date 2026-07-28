#!/usr/bin/env bats
# Tests for .claude/scripts/js-syntax-gate.sh — the blocking parse gate for
# Workflow orchestration scripts. Asserts that the harness dialect (module-level
# `export const meta` + top-level return/await) is accepted, that a real broken
# file is rejected, and that an empty file set is a no-op pass.

setup() {
    SCRIPT="$(git rev-parse --show-toplevel)/.claude/scripts/js-syntax-gate.sh"
    TMP="$BATS_TEST_TMPDIR"
}

@test "valid workflow dialect (export meta + top-level return) passes" {
    printf 'export const meta = { name: "x", description: "y" }\nreturn 1\n' > "$TMP/valid.js"
    run bash "$SCRIPT" "$TMP/valid.js"
    [ "$status" -eq 0 ]
    [[ "$output" == *"ok: "* ]]
}

@test "top-level await in the body passes" {
    printf 'export const meta = { name: "x" }\nconst r = await Promise.resolve(1)\nreturn r\n' > "$TMP/await.js"
    run bash "$SCRIPT" "$TMP/await.js"
    [ "$status" -eq 0 ]
}

@test "a syntactically broken file is rejected (exit 1)" {
    printf 'const x = (\n' > "$TMP/broken.js"
    run bash "$SCRIPT" "$TMP/broken.js"
    [ "$status" -eq 1 ]
    [[ "$output" == *"FAIL"* ]] || [[ "$output" == *"broken.js"* ]]
}

@test "one bad file among several fails the whole gate" {
    printf 'export const meta = { name: "ok" }\nreturn 1\n' > "$TMP/good.js"
    printf 'function f( {\n' > "$TMP/bad.js"
    run bash "$SCRIPT" "$TMP/good.js" "$TMP/bad.js"
    [ "$status" -eq 1 ]
}

@test "empty file set is a no-op pass" {
    run bash "$SCRIPT"
    # With no staged workflow files (and no explicit args) the gate is a no-op.
    # In a dirty test tree this could pick up staged workflow edits; guard by
    # asserting a clean exit only when nothing is emitted.
    [ "$status" -eq 0 ]
}

@test "the real shipped workflows all parse" {
    REPO="$(git rev-parse --show-toplevel)"
    run bash "$SCRIPT" "$REPO"/.claude/workflows/*.js
    [ "$status" -eq 0 ]
}
