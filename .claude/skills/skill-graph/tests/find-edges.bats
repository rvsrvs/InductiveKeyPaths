#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for skill-graph/scripts/find-edges.sh
#
# find-edges.sh scans SKILL.md files under the skills directory for invocation
# patterns and emits "SOURCE --> TARGET" lines.  Tests use a temporary skills
# fixture directory injected via the SKILLS_DIR override so the live skill tree
# is not required.

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    SKILL_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    SCRIPT="$SKILL_DIR/scripts/find-edges.sh"
    TMP_DIR="$(mktemp -d)"
    # find-edges.sh computes SKILLS_DIR="${SCRIPT_DIR}/../.."
    # To inject a fixture skills dir we place the script at:
    #   $TMP_DIR/skill-graph/scripts/find-edges.sh
    # so SKILLS_DIR resolves to $TMP_DIR (the fixture root).
    SHIM_SCRIPTS="$TMP_DIR/skill-graph/scripts"
    mkdir -p "$SHIM_SCRIPTS"
    cp "$SCRIPT" "$SHIM_SCRIPTS/find-edges.sh"
    SHIM_SCRIPT="$SHIM_SCRIPTS/find-edges.sh"
}

teardown() {
    rm -rf "$TMP_DIR"
}

# ---------------------------------------------------------------------------
# smoke
# ---------------------------------------------------------------------------

@test "smoke: find-edges exits 0 on an empty skills directory" {
    # No SKILL.md files in TMP_DIR → no edges, exits 0.
    run "$BREW_BASH" "$SHIM_SCRIPT"
    [ "$status" -eq 0 ]
}

# ---------------------------------------------------------------------------
# behavior
# ---------------------------------------------------------------------------

@test "behavior: detects /skill slash-invocation edge" {
    # alpha's SKILL.md invokes /beta
    mkdir -p "$TMP_DIR/alpha" "$TMP_DIR/beta"
    printf '# Alpha\nInvoke `/beta` for post-processing.\n' >"$TMP_DIR/alpha/SKILL.md"
    printf '# Beta\n' >"$TMP_DIR/beta/SKILL.md"
    run "$BREW_BASH" "$SHIM_SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"alpha --> beta"* ]]
}

@test "behavior: emits no edges when no SKILL.md files invoke each other" {
    mkdir -p "$TMP_DIR/alpha" "$TMP_DIR/beta"
    printf '# Alpha\nNo invocations here.\n' >"$TMP_DIR/alpha/SKILL.md"
    printf '# Beta\nAlso no invocations.\n' >"$TMP_DIR/beta/SKILL.md"
    run "$BREW_BASH" "$SHIM_SCRIPT"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "behavior: detects backtick skill invocation edge" {
    mkdir -p "$TMP_DIR/alpha" "$TMP_DIR/beta"
    printf '# Alpha\nUse the `beta` skill for review.\n' >"$TMP_DIR/alpha/SKILL.md"
    printf '# Beta\n' >"$TMP_DIR/beta/SKILL.md"
    run "$BREW_BASH" "$SHIM_SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"alpha --> beta"* ]]
}
