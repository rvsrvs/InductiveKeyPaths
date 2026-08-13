#!/usr/bin/env bats
# Judge tests for diagnostic-log.sh (Plan 2026-08-13 Phase 2).

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
SCRIPTS_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"
LIB="${SCRIPTS_DIR}/lib/diagnostic-log.sh"

setup() {
    export PROJECT_ROOT="${BATS_TEST_TMPDIR}"
}

@test "diagDeletesLogOnSuccess" {
    [ -f "$LIB" ]
    run "$BREW_BASH" -c '
        export BATS_TEST_FILENAME="'"$BATS_TEST_FILENAME"'"
        export PROJECT_ROOT="'"$PROJECT_ROOT"'"
        source "'"$LIB"'" || exit 1
        diag_init phase2-success
        printf "%s\n" "$DIAG_LOG_PATH" >"'"$PROJECT_ROOT"'/path.txt"
        exit 0
    '
    [ "$status" -eq 0 ]
    local path
    path="$(cat "$PROJECT_ROOT/path.txt")"
    [ -n "$path" ]
    [ ! -e "$path" ]
}

@test "diagKeepsLogOnFailure" {
    [ -f "$LIB" ]
    run "$BREW_BASH" -c '
        export BATS_TEST_FILENAME="'"$BATS_TEST_FILENAME"'"
        export PROJECT_ROOT="'"$PROJECT_ROOT"'"
        source "'"$LIB"'" || exit 1
        diag_init phase2-fail
        printf "%s\n" "$DIAG_LOG_PATH" >"'"$PROJECT_ROOT"'/path.txt"
        exit 1
    '
    [ "$status" -eq 1 ]
    local path
    path="$(cat "$PROJECT_ROOT/path.txt")"
    [ -n "$path" ]
    [ -f "$path" ]
    [[ "$output" == *"$path"* ]]
}

@test "heartbeatStartsAndStops" {
    [ -f "$LIB" ]
    run "$BREW_BASH" -c '
        export BATS_TEST_FILENAME="'"$BATS_TEST_FILENAME"'"
        export PROJECT_ROOT="'"$PROJECT_ROOT"'"
        source "'"$LIB"'" || exit 1
        start_heartbeat 60
        [[ -n "${HEARTBEAT_PID:-}" ]] || exit 2
        kill -0 "$HEARTBEAT_PID" || exit 3
        stop_heartbeat
        if kill -0 "$HEARTBEAT_PID" 2>/dev/null; then exit 4; fi
        exit 0
    '
    [ "$status" -eq 0 ]
}
