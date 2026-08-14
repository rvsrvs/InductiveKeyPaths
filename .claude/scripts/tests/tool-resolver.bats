#!/usr/bin/env bats
# Judge tests for tool-resolver.sh (Plan 2026-08-13 Phase 2).

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
SCRIPTS_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"
LIB="${SCRIPTS_DIR}/lib/tool-resolver.sh"

setup() {
    export PROJECT_ROOT="${BATS_TEST_TMPDIR}"
    mkdir -p "$PROJECT_ROOT/bin"
}

@test "resolverPrefersProjectBin" {
    [ -f "$LIB" ]
    printf '#!/opt/homebrew/bin/bash\necho project-bin\n' >"$PROJECT_ROOT/bin/demo-tool"
    chmod +x "$PROJECT_ROOT/bin/demo-tool"
    run "$BREW_BASH" -c '
        export BATS_TEST_FILENAME="'"$BATS_TEST_FILENAME"'"
        export PROJECT_ROOT="'"$PROJECT_ROOT"'"
        source "'"$LIB"'" || exit 1
        resolve_tool demo-tool
    '
    [ "$status" -eq 0 ]
    [[ "$output" == "$PROJECT_ROOT/bin/demo-tool" ]]
}

@test "resolverPrefersToolPath" {
    [ -f "$LIB" ]
    run "$BREW_BASH" -c '
        export BATS_TEST_FILENAME="'"$BATS_TEST_FILENAME"'"
        export PROJECT_ROOT="'"$PROJECT_ROOT"'"
        export TOOL_PATH="/tmp/explicit-demo-tool"
        source "'"$LIB"'" || exit 1
        resolve_tool demo-tool
    '
    [ "$status" -eq 0 ]
    [[ "$output" == "/tmp/explicit-demo-tool" ]]
}

@test "resolverFallsBackToPath" {
    [ -f "$LIB" ]
    run "$BREW_BASH" -c '
        export BATS_TEST_FILENAME="'"$BATS_TEST_FILENAME"'"
        export PROJECT_ROOT="'"$PROJECT_ROOT"'"
        unset TOOL_PATH
        source "'"$LIB"'" || exit 1
        resolve_tool bash
    '
    [ "$status" -eq 0 ]
    [[ "$output" == *bash* ]]
}

@test "resolverMissingIsOne" {
    [ -f "$LIB" ]
    run "$BREW_BASH" -c '
        export BATS_TEST_FILENAME="'"$BATS_TEST_FILENAME"'"
        export PROJECT_ROOT="'"$PROJECT_ROOT"'"
        unset TOOL_PATH
        source "'"$LIB"'" || exit 1
        resolve_tool definitely-not-a-real-tool-xyz
    '
    [ "$status" -eq 1 ]
}
