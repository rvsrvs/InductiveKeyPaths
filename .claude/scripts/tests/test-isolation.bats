#!/usr/bin/env bats
# Judge tests for bats isolation (Plan 2026-08-13-portable-aiprompts-harness-mechanisms Phase 1).

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
SCRIPTS_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"
ISO_LIB="${SCRIPTS_DIR}/lib/test-isolation.sh"
SIB_LIB="${SCRIPTS_DIR}/lib/wiki-sibling-path.sh"

@test "isolationRefusesUnsetProjectRoot" {
    run "$BREW_BASH" -c '
        export BATS_TEST_FILENAME="'"$BATS_TEST_FILENAME"'"
        unset PROJECT_ROOT
        source "'"$SIB_LIB"'"
    '
    [ "$status" -ne 0 ]
    [[ "$output" == *"wiki-sibling-path.sh"* ]]
}

@test "isolationAllowsProductionSource" {
    run "$BREW_BASH" -c '
        unset BATS_TEST_FILENAME PROJECT_ROOT
        source "'"$ISO_LIB"'" || exit 1
        require_test_isolation "wiki-sibling-path.sh"
    '
    [ "$status" -eq 0 ]
}

@test "isolationFingerprintDetectsStoreWrite" {
    local fixture
    [ -f "$ISO_LIB" ]
    fixture="$(mktemp -d)"
    mkdir -p "$fixture/refs/bugs"
    printf 'baseline\n' >"$fixture/refs/bugs/planted"
    run "$BREW_BASH" -c '
        export PROJECT_ROOT="'"$fixture"'"
        unset BATS_TEST_FILENAME
        source "'"$ISO_LIB"'" || exit 1
        baseline="$(gitbug_refs_fingerprint "$PROJECT_ROOT")"
        printf "planted-write\n" >"$PROJECT_ROOT/refs/bugs/planted"
        assert_gitbug_refs_unchanged "$PROJECT_ROOT" "$baseline"
    '
    rm -rf "$fixture"
    [ "$status" -ne 0 ]
}
