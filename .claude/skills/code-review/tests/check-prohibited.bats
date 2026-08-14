#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for code-review/scripts/check-prohibited.sh
#
# check-prohibited.sh greps a target directory for prohibited Swift constructs
# and exits 0 when none are found, or 1 when violations are detected.
# The script accepts an optional path argument (default: Sources/).

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    SKILL_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    SCRIPT="$SKILL_DIR/scripts/check-prohibited.sh"
    TMP_DIR="$(mktemp -d)"
}

teardown() {
    rm -rf "$TMP_DIR"
}

# ---------------------------------------------------------------------------
# smoke
# ---------------------------------------------------------------------------

@test "smoke: check-prohibited exits 0 on a clean directory" {
    mkdir -p "$TMP_DIR/Sources/Foo"
    cat >"$TMP_DIR/Sources/Foo/Clean.swift" <<'EOF'
struct Clean {
    func doWork() throws(MyError) -> Int { 42 }
}
EOF
    run "$BREW_BASH" "$SCRIPT" "$TMP_DIR/Sources"
    [ "$status" -eq 0 ]
}

# ---------------------------------------------------------------------------
# behavior
# ---------------------------------------------------------------------------

@test "behavior: check-prohibited detects @escaping and exits 1" {
    mkdir -p "$TMP_DIR/Sources/Foo"
    cat >"$TMP_DIR/Sources/Foo/Bad.swift" <<'EOF'
struct Bad {
    func register(callback: @escaping () -> Void) {}
}
EOF
    run "$BREW_BASH" "$SCRIPT" "$TMP_DIR/Sources"
    [ "$status" -eq 1 ]
    [[ "$output" == *"@escaping"* ]]
}

@test "behavior: check-prohibited detects AnyObject and reports FAIL" {
    mkdir -p "$TMP_DIR/Sources/Foo"
    cat >"$TMP_DIR/Sources/Foo/AO.swift" <<'EOF'
protocol Foo: AnyObject {}
EOF
    run "$BREW_BASH" "$SCRIPT" "$TMP_DIR/Sources"
    [ "$status" -eq 1 ]
    [[ "$output" == *"AnyObject"* ]]
}

@test "behavior: check-prohibited exits 0 and prints 'All checks passed' for clean sources" {
    mkdir -p "$TMP_DIR/Sources/Foo"
    cat >"$TMP_DIR/Sources/Foo/Good.swift" <<'EOF'
struct Good {
    func value() throws(AppError) -> String { "ok" }
}
EOF
    run "$BREW_BASH" "$SCRIPT" "$TMP_DIR/Sources"
    [ "$status" -eq 0 ]
    [[ "$output" == *"All checks passed"* ]]
}
