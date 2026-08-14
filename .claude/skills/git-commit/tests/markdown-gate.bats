#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for git-commit/scripts/markdown-gate.sh — the extracted Steps 8–9 gate.
load 'lib/test-utils.bash'
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() { setup_fixture; }
teardown() { teardown_fixture; }

# ---------------------------------------------------------------------------
# No markdown to gate
# ---------------------------------------------------------------------------

@test "no staged markdown: exits 0" {
    run "$BREW_BASH" "$MARKDOWN_GATE"
    [ "$status" -eq 0 ]
}

# ---------------------------------------------------------------------------
# Fixable structure violation: auto-fix + re-stage + pass
# ---------------------------------------------------------------------------

@test "fixable lint: exits 0" {
    write_and_stage "fix.md" <<'MD'
# Title

Some text with trailing space



More text.
MD
    run "$BREW_BASH" "$MARKDOWN_GATE" fix.md
    [ "$status" -eq 0 ]
}

@test "fixable lint: repaired file is re-staged (trailing space gone from index)" {
    write_and_stage "fix.md" <<'MD'
# Title

Some text with trailing space



More text.
MD
    "$BREW_BASH" "$MARKDOWN_GATE" fix.md
    # The staged blob must reflect the auto-fix, proving re-staging happened.
    run staged_blob "fix.md"
    [ "$status" -eq 0 ]
    ! printf '%s' "$output" | grep -q 'trailing space   $'
}

# ---------------------------------------------------------------------------
# Unfixable structure violation: blocks
# ---------------------------------------------------------------------------

@test "unfixable lint: exits 1" {
    write_and_stage "unfix.md" <<'MD'
# Title

## Same

text

## Same

more
MD
    run "$BREW_BASH" "$MARKDOWN_GATE" unfix.md
    [ "$status" -eq 1 ]
}

# ---------------------------------------------------------------------------
# Vale prose gate: error-level finding blocks; warning does not
# ---------------------------------------------------------------------------

@test "vale error-level finding (terminology): exits 1" {
    write_and_stage "vale.md" <<'MD'
# Title

An inductive keypath composes cleanly.
MD
    run "$BREW_BASH" "$MARKDOWN_GATE" vale.md
    [ "$status" -eq 1 ]
}

@test "clean markdown: exits 0 (no structure or prose findings)" {
    write_and_stage "clean.md" <<'MD'
# Title

An InductiveKeyPath composes cleanly.
MD
    run "$BREW_BASH" "$MARKDOWN_GATE" clean.md
    [ "$status" -eq 0 ]
}
