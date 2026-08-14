#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/check-workflow-parity.sh — the JS/Rhai workflow
# metadata drift guard. Each test writes throwaway fixture JS+Rhai files into a
# temp directory pair, points the script at them via CHECK_WF_JS_DIR /
# CHECK_WF_RHAI_DIR env vars, and asserts exit code and output.

setup() {
    SCRIPT="$(git rev-parse --show-toplevel)/.claude/scripts/check-workflow-parity.sh"
    JS_DIR="$(mktemp -d)"
    RHAI_DIR="$(mktemp -d)"
}

teardown() {
    rm -rf "$JS_DIR" "$RHAI_DIR"
}

# Write a minimal but valid JS workflow file.
write_js() {
    local name="$1" desc="$2"
    shift 2
    # Remaining args are phase titles.
    local phases=""
    for t in "$@"; do
        phases+="    { title: '${t}', detail: 'detail text' },\n"
    done
    printf "export const meta = {\n  name: '%s',\n  description: '%s',\n  phases: [\n%s  ],\n}\n" \
        "$name" "$desc" "$(printf '%b' "$phases")" \
        >"$JS_DIR/${name}.js"
}

# Write a minimal but valid Rhai workflow file.
write_rhai() {
    local name="$1" desc="$2"
    shift 2
    local phases=""
    for t in "$@"; do
        phases+="        #{ title: \"${t}\", detail: \"detail text\" },\n"
    done
    printf 'let meta = #{\n    name: "%s",\n    description: "%s",\n    phases: [\n%s    ],\n};\n' \
        "$name" "$desc" "$(printf '%b' "$phases")" \
        >"$RHAI_DIR/${name}.rhai"
}

# ---------------------------------------------------------------------------

@test "matching pair exits 0 with success message" {
    write_js   "alpha" "Does the alpha thing" "Discover" "Implement" "Review"
    write_rhai "alpha" "Does the alpha thing" "Discover" "Implement" "Review"

    run env CHECK_WF_JS_DIR="$JS_DIR" CHECK_WF_RHAI_DIR="$RHAI_DIR" \
        "$BREW_BASH" "$SCRIPT"

    [ "$status" -eq 0 ]
    [[ "$output" == *"parity"* ]]
    [[ "$output" == *"agree"* ]]
}

@test "meta.name mismatch exits 1" {
    write_js   "alpha" "Same desc" "Phase"
    write_rhai "beta"  "Same desc" "Phase"
    # Rename rhai to alpha so file-stem matches but internal name differs.
    mv "$RHAI_DIR/beta.rhai" "$RHAI_DIR/alpha.rhai"

    run env CHECK_WF_JS_DIR="$JS_DIR" CHECK_WF_RHAI_DIR="$RHAI_DIR" \
        "$BREW_BASH" "$SCRIPT"

    [ "$status" -eq 1 ]
    [[ "$output" == *"meta.name mismatch"* ]]
}

@test "meta.description mismatch exits 1" {
    write_js   "alpha" "JS description"   "Phase"
    write_rhai "alpha" "Rhai description" "Phase"

    run env CHECK_WF_JS_DIR="$JS_DIR" CHECK_WF_RHAI_DIR="$RHAI_DIR" \
        "$BREW_BASH" "$SCRIPT"

    [ "$status" -eq 1 ]
    [[ "$output" == *"meta.description mismatch"* ]]
}

@test "phase title mismatch exits 1" {
    write_js   "alpha" "Same desc" "Discover" "Implement"
    write_rhai "alpha" "Same desc" "Discover" "Deploy"

    run env CHECK_WF_JS_DIR="$JS_DIR" CHECK_WF_RHAI_DIR="$RHAI_DIR" \
        "$BREW_BASH" "$SCRIPT"

    [ "$status" -eq 1 ]
    [[ "$output" == *"phase titles mismatch"* ]]
}

@test "JS file without Rhai mirror exits 1" {
    write_js "alpha" "Some desc" "Phase"
    # No Rhai file written.

    run env CHECK_WF_JS_DIR="$JS_DIR" CHECK_WF_RHAI_DIR="$RHAI_DIR" \
        "$BREW_BASH" "$SCRIPT"

    [ "$status" -eq 1 ]
    [[ "$output" == *"has no Rhai mirror"* ]]
}

@test "Rhai file without JS source exits 1" {
    write_rhai "alpha" "Some desc" "Phase"
    # No JS file written.

    run env CHECK_WF_JS_DIR="$JS_DIR" CHECK_WF_RHAI_DIR="$RHAI_DIR" \
        "$BREW_BASH" "$SCRIPT"

    [ "$status" -eq 1 ]
    [[ "$output" == *"has no JS source"* ]]
}

@test "multiple workflows all matching exits 0" {
    write_js   "wf1" "Desc one" "A" "B"
    write_rhai "wf1" "Desc one" "A" "B"
    write_js   "wf2" "Desc two" "X" "Y" "Z"
    write_rhai "wf2" "Desc two" "X" "Y" "Z"

    run env CHECK_WF_JS_DIR="$JS_DIR" CHECK_WF_RHAI_DIR="$RHAI_DIR" \
        "$BREW_BASH" "$SCRIPT"

    [ "$status" -eq 0 ]
}

@test "real repo workflows are in parity" {
    run "$BREW_BASH" "$SCRIPT"

    [ "$status" -eq 0 ]
}

# Regression test for bug b7b1482905: session-audit Rhai description leaked the
# whenToUse text instead of the short summary, causing parity exit 1.
# Before fix: Rhai description was "When a session is winding down..." (the
# whenToUse sentence). After fix: Rhai description matches the JS summary.
@test "description must be the summary not the whenToUse sentence (b7b1482905)" {
    local WHEN_TO_USE="When a session is winding down and you want to surface missed skill invocations."
    local SUMMARY="Parallel session-signal gather, then synthesis into prioritized gap findings."

    # Both JS and Rhai use the short SUMMARY — this is the fixed state; must exit 0.
    write_js   "session-audit" "$SUMMARY"   "Gather" "Analyze"
    write_rhai "session-audit" "$SUMMARY"   "Gather" "Analyze"

    run env CHECK_WF_JS_DIR="$JS_DIR" CHECK_WF_RHAI_DIR="$RHAI_DIR" \
        "$BREW_BASH" "$SCRIPT"

    [ "$status" -eq 0 ]

    # Verify the bug scenario (Rhai used WHEN_TO_USE instead of SUMMARY) exits 1.
    rm -f "$JS_DIR/session-audit.js" "$RHAI_DIR/session-audit.rhai"
    write_js   "session-audit" "$SUMMARY"   "Gather" "Analyze"
    write_rhai "session-audit" "$WHEN_TO_USE" "Gather" "Analyze"

    run env CHECK_WF_JS_DIR="$JS_DIR" CHECK_WF_RHAI_DIR="$RHAI_DIR" \
        "$BREW_BASH" "$SCRIPT"

    [ "$status" -eq 1 ]
    [[ "$output" == *"meta.description mismatch"* ]]
}
