#!/usr/bin/env bats

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
TESTS_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")" && pwd)"
SCRIPT="${TESTS_DIR}/../scripts/extract-descriptions.sh"

setup() {
    FIXTURE_ROOT="$(mktemp -d)"
    mkdir -p "$FIXTURE_ROOT/skills/alpha" "$FIXTURE_ROOT/skills/beta"
    cat >"$FIXTURE_ROOT/skills/alpha/SKILL.md" <<'EOF'
---
name: alpha
description: This skill should be used when the user asks to do alpha.
---

# Alpha
EOF
    cat >"$FIXTURE_ROOT/skills/beta/SKILL.md" <<'EOF'
---
name: beta
description: >
  This skill should be used when the user asks
  to do beta work.
---

# Beta
EOF
}

teardown() {
    rm -rf "$FIXTURE_ROOT"
}

@test "smoke: extract-descriptions --help exits 0" {
    run "$BREW_BASH" "$SCRIPT" --help
    [ "$status" -eq 0 ]
    [[ "$output" == *"Usage:"* ]]
}

@test "behavior: emits one record per SKILL.md with char counts" {
    run "$BREW_BASH" "$SCRIPT" --dir "$FIXTURE_ROOT/skills"
    [ "$status" -eq 0 ]
    [[ "$output" == *"alpha/SKILL.md"* ]]
    [[ "$output" == *"beta/SKILL.md"* ]]
    [[ "$output" == *"do alpha"* ]]
    [[ "$output" == *"do beta work"* ]]
}

@test "behavior: missing dir exits 1" {
    run "$BREW_BASH" "$SCRIPT" --dir "$FIXTURE_ROOT/missing"
    [ "$status" -eq 1 ]
    [[ "$output" == *"not found"* ]]
}
