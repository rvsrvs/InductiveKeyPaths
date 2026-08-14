#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for xcode-build-expert/scripts/detect-build-environment.sh
#
# detect-build-environment.sh probes whether the Xcode IDE is installed and
# running, then emits BUILD_ENV=mcp|xcodebuild|unavailable.  All external
# process checks (xcode-select, pgrep) are stubbed via a temporary bin directory
# prepended to PATH so the tests are hermetic and do not depend on whether Xcode
# is actually installed or running on the test host.

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    SKILL_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    SCRIPT="$SKILL_DIR/scripts/detect-build-environment.sh"
    TMP_DIR="$(mktemp -d)"
    STUB_BIN="$TMP_DIR/stub-bin"
    mkdir -p "$STUB_BIN"
}

teardown() {
    rm -rf "$TMP_DIR"
}

# Helper: create a stub that exits with the given code.
_stub() {
    local name="$1"
    local exit_code="$2"
    printf '#!/bin/sh\nexit %s\n' "$exit_code" >"$STUB_BIN/$name"
    chmod +x "$STUB_BIN/$name"
}

# ---------------------------------------------------------------------------
# smoke
# ---------------------------------------------------------------------------

@test "smoke: detect-build-environment exits 0" {
    # No /Applications/Xcode.app in the test env and stubs xcode-select to fail.
    _stub xcode-select 1
    _stub pgrep 1
    run env PATH="$STUB_BIN:$PATH" "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
}

# ---------------------------------------------------------------------------
# behavior
# ---------------------------------------------------------------------------

@test "behavior: emits BUILD_ENV=unavailable on a system with no Xcode installation" {
    # This test is meaningful only when /Applications/Xcode.app does not exist,
    # because the script checks that path before calling xcode-select.
    # Skip if the app bundle is present (the stubbed xcode-select cannot override it).
    if [[ -d "/Applications/Xcode.app" ]]; then
        skip "/Applications/Xcode.app present — unavailable path not reachable on this host"
    fi
    _stub xcode-select 1
    _stub pgrep 1
    run env PATH="$STUB_BIN:$PATH" "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
    [ "$output" = "BUILD_ENV=unavailable" ]
}

@test "behavior: emits BUILD_ENV=xcodebuild when xcode-select succeeds but Xcode IDE is not running" {
    # xcode-select exits 0 → Xcode installed; pgrep exits 1 → IDE not running.
    _stub xcode-select 0
    _stub pgrep 1
    run env PATH="$STUB_BIN:$PATH" "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
    [ "$output" = "BUILD_ENV=xcodebuild" ]
}

@test "behavior: emits BUILD_ENV=mcp when xcode-select succeeds and Xcode IDE is running" {
    # xcode-select exits 0 → Xcode installed; pgrep exits 0 → IDE running.
    _stub xcode-select 0
    _stub pgrep 0
    run env PATH="$STUB_BIN:$PATH" "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
    [ "$output" = "BUILD_ENV=mcp" ]
}
