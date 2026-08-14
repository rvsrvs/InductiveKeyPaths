#!/usr/bin/env bats

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
TESTS_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")" && pwd)"
SCRIPT="${TESTS_DIR}/../scripts/scaffold-skill.sh"

setup() {
    FIXTURE_ROOT="$(mktemp -d)"
}

teardown() {
    rm -rf "$FIXTURE_ROOT"
}

@test "smoke: scaffold-skill --help exits 0" {
    run "$BREW_BASH" "$SCRIPT" --help
    [ "$status" -eq 0 ]
    [[ "$output" == *"Usage:"* ]]
}

@test "behavior: creates skill tree under --root" {
    run "$BREW_BASH" "$SCRIPT" demo-skill --root "$FIXTURE_ROOT"
    [ "$status" -eq 0 ]
    [ -d "$FIXTURE_ROOT/.claude/skills/demo-skill/references" ]
    [ -d "$FIXTURE_ROOT/.claude/skills/demo-skill/scripts" ]
    [ -d "$FIXTURE_ROOT/.claude/skills/demo-skill/assets" ]
    [ -d "$FIXTURE_ROOT/.claude/skills/demo-skill/tests/lib" ]
    [ -f "$FIXTURE_ROOT/.claude/skills/demo-skill/SKILL.md" ]
}

@test "behavior: --with-scripts writes runner and bats without clobbering SKILL.md" {
    mkdir -p "$FIXTURE_ROOT/.claude/skills/kept/references"
    echo "keep-me" >"$FIXTURE_ROOT/.claude/skills/kept/SKILL.md"
    run "$BREW_BASH" "$SCRIPT" kept --root "$FIXTURE_ROOT" --with-scripts
    [ "$status" -eq 0 ]
    [ "$(cat "$FIXTURE_ROOT/.claude/skills/kept/SKILL.md")" = "keep-me" ]
    [ -x "$FIXTURE_ROOT/.claude/skills/kept/tests/run-tests.sh" ]
    [ -f "$FIXTURE_ROOT/.claude/skills/kept/tests/kept.bats" ]
}

@test "behavior: rejects non-kebab name" {
    run "$BREW_BASH" "$SCRIPT" NotValid --root "$FIXTURE_ROOT"
    [ "$status" -eq 2 ]
    [[ "$output" == *"lowercase-kebab"* ]]
}
