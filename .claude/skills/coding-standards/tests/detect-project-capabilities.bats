#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for coding-standards/scripts/detect-project-capabilities.sh
#
# detect-project-capabilities.sh reads Package.swift and README.md from the
# repo root (via git rev-parse --show-toplevel) and emits KEY=VALUE lines for
# EMBEDDED and MACROS capability flags.

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    SKILL_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    SCRIPT="$SKILL_DIR/scripts/detect-project-capabilities.sh"
    TMP_DIR="$(mktemp -d)"
    # Create a minimal git repo so git rev-parse --show-toplevel succeeds
    git init -q "$TMP_DIR"
    git -C "$TMP_DIR" config user.email "test@test.local"
    git -C "$TMP_DIR" config user.name "Test Suite"
    _OLD_PWD="$PWD"
    cd "$TMP_DIR" || return 1
}

teardown() {
    cd "$_OLD_PWD" || return 1
    rm -rf "$TMP_DIR"
}

# ---------------------------------------------------------------------------
# smoke
# ---------------------------------------------------------------------------

@test "smoke: detect-project-capabilities exits 0 with no Package.swift" {
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
}

# ---------------------------------------------------------------------------
# behavior
# ---------------------------------------------------------------------------

@test "behavior: emits EMBEDDED=false and MACROS=false when Package.swift has neither" {
    cat >"$TMP_DIR/Package.swift" <<'EOF'
// swift-tools-version:5.9
import PackageDescription
let package = Package(name: "Plain")
EOF
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^EMBEDDED=false$'
    printf '%s\n' "$output" | grep -q '^MACROS=false$'
}

@test "behavior: emits MACROS=true when Package.swift contains .macro(" {
    cat >"$TMP_DIR/Package.swift" <<'EOF'
// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "WithMacros",
    targets: [
        .macro(name: "MyMacros", dependencies: [])
    ]
)
EOF
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^MACROS=true$'
}

@test "behavior: emits EMBEDDED=true when Package.swift references Embedded" {
    cat >"$TMP_DIR/Package.swift" <<'EOF'
// swift-tools-version:5.9
import PackageDescription
// -enable-experimental-feature Embedded
let package = Package(name: "EmbeddedDemo")
EOF
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^EMBEDDED=true$'
}
