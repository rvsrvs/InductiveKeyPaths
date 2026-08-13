#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for phase-review/scripts/find-macro-impl-files.sh
#
# find-macro-impl-files.sh exits 0 with no output when the project has no macro
# targets (Gate 1) or when HEAD~1..HEAD touches no Swift files in a macro
# implementation target (Gate 2).  Both gates are testable with a minimal git
# repo fixture: no external network calls, no Xcode required.

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    SKILL_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    SCRIPT="$SKILL_DIR/scripts/find-macro-impl-files.sh"
    TMP_DIR="$(mktemp -d)"
    # Create a minimal git repo so git rev-parse --show-toplevel and
    # git diff HEAD~1 HEAD succeed inside the script.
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

# Make an initial commit so HEAD~1 is valid.
_make_initial_commit() {
    touch "$TMP_DIR/README.md"
    git -C "$TMP_DIR" add README.md
    git -C "$TMP_DIR" commit -q -m "init"
}

# ---------------------------------------------------------------------------
# smoke
# ---------------------------------------------------------------------------

@test "smoke: exits 0 when Package.swift is absent" {
    # No Package.swift → Gate 1 fires immediately (grep exits 1 on missing file,
    # script exits 0). The grep error line may appear on stderr; we only assert
    # the exit status here since the script contract is exit 0 / no stdout.
    _make_initial_commit
    # Add a second commit so HEAD~1 is valid.
    touch "$TMP_DIR/some.swift"
    git -C "$TMP_DIR" add some.swift
    git -C "$TMP_DIR" commit -q -m "second"
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
}

# ---------------------------------------------------------------------------
# behavior
# ---------------------------------------------------------------------------

@test "behavior: exits 0 with no output when Package.swift has no .macro( target" {
    # Gate 1: no .macro( call → script exits 0 immediately.
    cat >"$TMP_DIR/Package.swift" <<'EOF'
// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "PlainLib",
    targets: [
        .target(name: "PlainLib")
    ]
)
EOF
    _make_initial_commit
    mkdir -p "$TMP_DIR/Sources/PlainLib"
    touch "$TMP_DIR/Sources/PlainLib/Foo.swift"
    git -C "$TMP_DIR" add .
    git -C "$TMP_DIR" commit -q -m "add source"
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
}

@test "behavior: exits 0 with no output when macro target exists but HEAD diff has no Swift changes" {
    # Gate 2: Package.swift has .macro( but the commit diff has no .swift files.
    cat >"$TMP_DIR/Package.swift" <<'EOF'
// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "WithMacros",
    targets: [
        .macro(name: "MyMacros", dependencies: ["SwiftCompilerPlugin"])
    ]
)
EOF
    _make_initial_commit
    # Commit only a non-Swift file.
    touch "$TMP_DIR/notes.txt"
    git -C "$TMP_DIR" add notes.txt
    git -C "$TMP_DIR" commit -q -m "add notes"
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "behavior: prints implementation file path when macro impl target has Swift changes in HEAD" {
    # Gate 2 passes: a .swift file under Sources/MyMacros/ is in HEAD~1..HEAD diff.
    cat >"$TMP_DIR/Package.swift" <<'EOF'
// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "WithMacros",
    targets: [
        .macro(name: "MyMacros", dependencies: ["SwiftCompilerPlugin"])
    ]
)
EOF
    _make_initial_commit
    mkdir -p "$TMP_DIR/Sources/MyMacros"
    printf 'import SwiftCompilerPlugin\n' >"$TMP_DIR/Sources/MyMacros/Plugin.swift"
    git -C "$TMP_DIR" add .
    git -C "$TMP_DIR" commit -q -m "add macro plugin"
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Sources/MyMacros/Plugin.swift"* ]]
}
