#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for skill-graph/scripts/graph-stale.sh
#
# graph-stale.sh checks whether a skill's assets/graph.mmd is current relative
# to the skill's own SKILL.md and the SKILL.md files of its directly invoked
# dependencies.  Tests use a fixture skill tree so the live skills directory is
# not required.

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    SKILL_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    SCRIPT="$SKILL_DIR/scripts/graph-stale.sh"
    TMP_DIR="$(mktemp -d)"
    # graph-stale.sh computes SKILLS_DIR="${SCRIPT_DIR}/../.."
    # Place the shim at $TMP_DIR/skill-graph/scripts/ so SKILLS_DIR = $TMP_DIR.
    SHIM_DIR="$TMP_DIR/skill-graph/scripts"
    mkdir -p "$SHIM_DIR"
    cp "$SCRIPT" "$SHIM_DIR/graph-stale.sh"
    # find-edges.sh is called as ${SCRIPT_DIR}/find-edges.sh
    cp "$SKILL_DIR/scripts/find-edges.sh" "$SHIM_DIR/find-edges.sh"
    SHIM_SCRIPT="$SHIM_DIR/graph-stale.sh"
    # Create a fixture skill under TMP_DIR (SKILLS_DIR root)
    mkdir -p "$TMP_DIR/myskill/assets"
    printf '# MySkill\n' >"$TMP_DIR/myskill/SKILL.md"
}

teardown() {
    rm -rf "$TMP_DIR"
}

# ---------------------------------------------------------------------------
# smoke
# ---------------------------------------------------------------------------

@test "smoke: graph-stale exits 0 and prints MISSING when no graph.mmd exists" {
    run "$BREW_BASH" "$SHIM_SCRIPT" "myskill"
    [ "$status" -eq 0 ]
    [ "$output" = "MISSING" ]
}

# ---------------------------------------------------------------------------
# behavior
# ---------------------------------------------------------------------------

@test "behavior: prints CURRENT when graph.mmd is newer than SKILL.md" {
    # Create SKILL.md first, then graph.mmd with a guaranteed newer mtime.
    printf '# MySkill\n' >"$TMP_DIR/myskill/SKILL.md"
    sleep 1
    printf 'flowchart LR\n' >"$TMP_DIR/myskill/assets/graph.mmd"
    run "$BREW_BASH" "$SHIM_SCRIPT" "myskill"
    [ "$status" -eq 0 ]
    [ "$output" = "CURRENT" ]
}

@test "behavior: prints STALE when SKILL.md is newer than graph.mmd" {
    # Create graph.mmd first, then touch SKILL.md.
    printf 'flowchart LR\n' >"$TMP_DIR/myskill/assets/graph.mmd"
    sleep 1
    printf '# MySkill updated\n' >"$TMP_DIR/myskill/SKILL.md"
    run "$BREW_BASH" "$SHIM_SCRIPT" "myskill"
    [ "$status" -eq 0 ]
    [[ "$output" == STALE:* ]]
}

@test "behavior: accepts a trailing slash on the skill name" {
    run "$BREW_BASH" "$SHIM_SCRIPT" "myskill/"
    [ "$status" -eq 0 ]
    # graph.mmd absent → MISSING, not an error about the slash.
    [ "$output" = "MISSING" ]
}

@test "behavior: accepts a SKILL.md path as argument" {
    # Pass the full path to SKILL.md — script strips the filename and uses basename.
    run "$BREW_BASH" "$SHIM_SCRIPT" "$TMP_DIR/myskill/SKILL.md"
    [ "$status" -eq 0 ]
    # graph.mmd absent → MISSING
    [ "$output" = "MISSING" ]
}
