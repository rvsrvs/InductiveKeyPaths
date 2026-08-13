#!/usr/bin/env bats
# Judge tests for yq-helpers.sh (Plan 2026-08-13 Phase 2).

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
SCRIPTS_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"
LIB="${SCRIPTS_DIR}/lib/yq-helpers.sh"

setup() {
    export PROJECT_ROOT="${BATS_TEST_TMPDIR}"
    if ! command -v yq >/dev/null 2>&1; then
        skip "yq not installed"
    fi
    if ! yq --version 2>/dev/null | grep -qi mikefarah; then
        skip "yq is present but not mikefarah"
    fi
}

@test "yqReadWriteRoundTrip" {
    [ -f "$LIB" ]
    local fixture
    fixture="$PROJECT_ROOT/sample.yaml"
    printf 'name: before\n' >"$fixture"
    run "$BREW_BASH" -c '
        export BATS_TEST_FILENAME="'"$BATS_TEST_FILENAME"'"
        export PROJECT_ROOT="'"$PROJECT_ROOT"'"
        source "'"$LIB"'" || exit 1
        yq_write "'"$fixture"'" ".name" "after" || exit 1
        yq_read "'"$fixture"'" ".name"
    '
    [ "$status" -eq 0 ]
    [[ "$output" == "after" ]]
}

@test "yqRejectsInvalidFile" {
    [ -f "$LIB" ]
    printf ':\n  - not: [valid\n' >"$PROJECT_ROOT/bad.yaml"
    run "$BREW_BASH" -c '
        export BATS_TEST_FILENAME="'"$BATS_TEST_FILENAME"'"
        export PROJECT_ROOT="'"$PROJECT_ROOT"'"
        source "'"$LIB"'" || exit 1
        yq_file_exists_and_valid "'"$PROJECT_ROOT/bad.yaml"'"
    '
    [ "$status" -ne 0 ]
}
