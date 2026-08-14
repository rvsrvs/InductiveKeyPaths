#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for skill-review/scripts/vale-signals.sh
#
# Verifies exit-code contract, key presence, and integer-typed signal values.
# Does not test the VALE_AVAILABLE=no branch (vale is required on this machine).
load 'lib/test-utils.bash'
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

# ---------------------------------------------------------------------------
# Fixture: minimal isolated git repo with a single test skill
# ---------------------------------------------------------------------------

setup() {
    FIXTURE_ROOT="$(mktemp -d)"
    _OLD_PWD="$PWD"

    git init -q "$FIXTURE_ROOT"
    git -C "$FIXTURE_ROOT" config user.email "test@test.local"
    git -C "$FIXTURE_ROOT" config user.name "Test Suite"

    # Copy the script into the fixture so BASH_SOURCE self-location resolves
    # to the fixture's .claude/skills/skill-review/scripts/, matching where
    # test-skill is installed.
    mkdir -p "$FIXTURE_ROOT/.claude/skills/skill-review/scripts"
    cp "$VALE_SIGNALS" "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/vale-signals.sh"
    VALE_SIGNALS_FIXTURE="$FIXTURE_ROOT/.claude/skills/skill-review/scripts/vale-signals.sh"

    mkdir -p "$FIXTURE_ROOT/.claude/skills/test-skill"
    cat >"$FIXTURE_ROOT/.claude/skills/test-skill/SKILL.md" <<'EOF'
---
name: test-skill
description: This skill should be used when testing vale-signals.sh in isolation.
---
# Test Skill
A minimal skill created by the test suite.
EOF

    cd "$FIXTURE_ROOT" || return 1
}

teardown() {
    cd "$_OLD_PWD" || return 1
    rm -rf "$FIXTURE_ROOT"
    unset FIXTURE_ROOT _OLD_PWD
}

# ---------------------------------------------------------------------------
# Exit-code contract
# ---------------------------------------------------------------------------

@test "exits 0 on valid skill in fixture" {
    run "$BREW_BASH" "$VALE_SIGNALS_FIXTURE" test-skill
    [ "$status" -eq 0 ]
}

@test "exits 1 on nonexistent skill" {
    run "$BREW_BASH" "$VALE_SIGNALS_FIXTURE" no-such-skill
    [ "$status" -eq 1 ]
}

# ---------------------------------------------------------------------------
# Key presence
# ---------------------------------------------------------------------------

@test "emits VALE_AVAILABLE key" {
    run "$BREW_BASH" "$VALE_SIGNALS_FIXTURE" test-skill
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^VALE_AVAILABLE='
}

@test "VALE_AVAILABLE=yes when vale is installed" {
    run "$BREW_BASH" "$VALE_SIGNALS_FIXTURE" test-skill
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^VALE_AVAILABLE=yes$'
}

@test "emits all required VALE_* signal keys when vale is available" {
    run "$BREW_BASH" "$VALE_SIGNALS_FIXTURE" test-skill
    [ "$status" -eq 0 ]
    for key in VALE_ERRORS VALE_WARNINGS VALE_SUGGESTIONS \
        VALE_IMPERATIVE VALE_FILLER VALE_LEADINS VALE_AMBIGUOUSREFS VALE_TERMINOLOGY; do
        printf '%s\n' "$output" | grep -q "^${key}="
    done
}

# ---------------------------------------------------------------------------
# Signal types
# ---------------------------------------------------------------------------

@test "VALE_ERRORS value is a non-negative integer" {
    run "$BREW_BASH" "$VALE_SIGNALS_FIXTURE" test-skill
    [ "$status" -eq 0 ]
    count=$(printf '%s\n' "$output" | sed -n 's/^VALE_ERRORS=//p')
    [[ "$count" =~ ^[0-9]+$ ]]
}

# ---------------------------------------------------------------------------
# Regression: real skill — path derivation and end-to-end behavior
# ---------------------------------------------------------------------------

@test "regression: session-audit emits VALE_AVAILABLE=yes with integer VALE_ERRORS" {
    REAL_REPO="$(cd "$_SKILL_REVIEW_DIR" && git rev-parse --show-toplevel)"
    run "$BREW_BASH" -c "cd '$REAL_REPO' && '$BREW_BASH' .claude/skills/skill-review/scripts/vale-signals.sh session-audit"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^VALE_AVAILABLE=yes$'
    count=$(printf '%s\n' "$output" | sed -n 's/^VALE_ERRORS=//p')
    [[ "$count" =~ ^[0-9]+$ ]]
}
