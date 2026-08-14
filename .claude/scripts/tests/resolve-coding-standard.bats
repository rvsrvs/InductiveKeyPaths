#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for .claude/scripts/resolve-coding-standard.sh — locates the file(s) defining a
# coding-standards rule for a keyword instead of an agent hand-walking the reference tree.
#
# Uses a synthetic fixture tree (via CODING_STANDARDS_REFERENCES_DIR) shaped like the real
# coding-standards tree: a quick-reference table (pointer, no link), a README index entry
# (pointer, with link), and a numbered file with a heading (the defining section) — so the
# HEADING / POINTER / BODY classification is exercised without depending on live repo content.

BREW_BASH="/opt/homebrew/bin/bash"
SCRIPT="${BATS_TEST_DIRNAME}/../resolve-coding-standard.sh"

setup() {
    FIXTURE_ROOT="$(mktemp -d)"
    mkdir -p "$FIXTURE_ROOT/topic"

    cat >"$FIXTURE_ROOT/README.md" <<'EOF'
# Standards Hub

- [Widget Factories Are Prohibited](./topic/01-Widgets.md)
EOF

    cat >"$FIXTURE_ROOT/topic/01-Widgets.md" <<'EOF'
# Widget Factories Are Prohibited

Static widget factories are banned throughout the codebase.
EOF

    export CODING_STANDARDS_REFERENCES_DIR="$FIXTURE_ROOT"
}

teardown() {
    rm -rf "$FIXTURE_ROOT"
    unset CODING_STANDARDS_REFERENCES_DIR
}

@test "usage error with no arguments" {
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 2 ]
}

@test "errors when the references directory is missing" {
    export CODING_STANDARDS_REFERENCES_DIR="$FIXTURE_ROOT/does-not-exist"
    run "$BREW_BASH" "$SCRIPT" "widget factories"
    [ "$status" -eq 2 ]
    [[ "$output" == *"not found"* ]]
}

@test "finds the defining heading for a real keyword" {
    run "$BREW_BASH" "$SCRIPT" "widget factories"
    [ "$status" -eq 0 ]
    [[ "$output" == *"HEADING (defining section):"* ]]
    [[ "$output" == *"topic/01-Widgets.md:1:"* ]]
}

@test "resolves the README pointer's link target" {
    run "$BREW_BASH" "$SCRIPT" "widget factories"
    [ "$status" -eq 0 ]
    [[ "$output" == *"POINTER (see linked target):"* ]]
    # Outside the real repo, relpath has no REPO_ROOT prefix to strip, and realpath
    # canonicalizes symlinks (e.g. macOS /var -> /private/var) — assert the resolved
    # target ends with the expected relative suffix, not an exact relative path.
    [[ "$output" == *"-> "*"/topic/01-Widgets.md"* ]]
}

@test "reports no matches for a keyword absent from the tree" {
    run "$BREW_BASH" "$SCRIPT" "nonexistent zzz topic"
    [ "$status" -eq 1 ]
    [[ "$output" == *"(no matches)"* ]]
}

@test "mixed hit and miss across multiple keywords still exits 0" {
    run "$BREW_BASH" "$SCRIPT" "widget factories" "nonexistent zzz topic"
    [ "$status" -eq 0 ]
    [[ "$output" == *"HEADING (defining section):"* ]]
    [[ "$output" == *"(no matches)"* ]]
}
