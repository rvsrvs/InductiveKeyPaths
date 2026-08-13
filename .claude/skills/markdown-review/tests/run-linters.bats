#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for run-linters.sh — deterministic markdown lint runner.
#
# Fully hermetic: fixtures live under BATS_TMPDIR (outside the repo tree), so the
# suite never writes into tracked directories. Files outside the repo match only
# the `[*.md]` tier of .vale.ini, which enables Terminology (error) — enough to
# exercise both the pass path and the errors-only block path. The warning tiers
# (plans/**, .claude/skills/**) match by repo-relative path and so cannot be
# reached from an external fixture without polluting the repo; the errors-only
# behaviour is implemented by the `select(.Severity == "error")` jq filter in
# run-linters.sh and covered by the error/clean pair below.

setup() {
    REPO=$(git rev-parse --show-toplevel)
    SCRIPT="$REPO/.claude/skills/markdown-review/scripts/run-linters.sh"
    FIXDIR="$BATS_TMPDIR/mdrev-$$"
    mkdir -p "$FIXDIR"

    printf '# Title\n\nA clean note about InductiveKeyPath composition.\n' \
        >"$FIXDIR/clean.md"
    printf '# Title\n\nAn Inductive KeyPath composes with a lens.\n' \
        >"$FIXDIR/error.md"
}

teardown() {
    rm -rf "$FIXDIR"
}

@test "clean file passes with exit 0" {
    run "$BREW_BASH" "$SCRIPT" "$FIXDIR/clean.md"
    [ "$status" -eq 0 ]
}

@test "terminology error fails with exit 1" {
    run "$BREW_BASH" "$SCRIPT" "$FIXDIR/error.md"
    [ "$status" -eq 1 ]
    [[ "$output" == *"InductiveKeyPath"* ]]
}

@test "no markdown files (empty staged set) exits 0 with message" {
    # Throwaway git repo with an empty index exercises the staged-set branch.
    tmp="$BATS_TMPDIR/emptyrepo-$$"
    mkdir -p "$tmp"
    git -C "$tmp" init -q
    run "$BREW_BASH" -c "cd '$tmp' && "$BREW_BASH" '$SCRIPT'"
    rm -rf "$tmp"
    [ "$status" -eq 0 ]
    [[ "$output" == *"No markdown files to lint."* ]]
}

@test "empty file list never invokes markdownlint --fix" {
    # Regression pin (bug ea4be97): the early guard must short-circuit BEFORE the
    # markdownlint --fix call site, so a zero-arg / empty-expansion invocation can
    # never feed a repo-wide-glob --fix. Shim markdownlint-cli2 onto PATH and fail
    # the test if it is ever called on the empty-set path.
    tmp="$BATS_TMPDIR/nofix-$$"
    mkdir -p "$tmp/bin"
    git -C "$tmp" init -q
    cat >"$tmp/bin/markdownlint-cli2" <<'EOF'
#!/opt/homebrew/bin/bash
echo "MARKDOWNLINT_INVOKED $*" >&2
exit 0
EOF
    chmod +x "$tmp/bin/markdownlint-cli2"
    run "$BREW_BASH" -c "cd '$tmp' && PATH='$tmp/bin:$PATH' "$BREW_BASH" '$SCRIPT'"
    rm -rf "$tmp"
    [ "$status" -eq 0 ]
    [[ "$output" == *"No markdown files to lint."* ]]
    [[ "$output" != *"MARKDOWNLINT_INVOKED"* ]]
}

@test "non-empty list still lints normally" {
    # A clean file with an explicit arg still passes (guard does not block work).
    run "$BREW_BASH" "$SCRIPT" "$FIXDIR/clean.md"
    [ "$status" -eq 0 ]
    [[ "$output" != *"No markdown files to lint."* ]]
}
