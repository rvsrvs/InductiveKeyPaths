#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for skill-graph/scripts/generate-focus-graph.sh
#
# generate-focus-graph.sh needs mmdc or npx to render a PNG.  The tests inject
# a stub mmdc (via a temporary bin dir prepended to PATH) that creates the
# expected output file without the real renderer.  The script also reads a
# categories.md file; the real one from the skill is used since the script is
# run from its own location.

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    SKILL_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    SCRIPT="$SKILL_DIR/scripts/generate-focus-graph.sh"
    TMP_DIR="$(mktemp -d)"

    # Create a stub mmdc that reads -i and -o flags and creates the output file.
    STUB_BIN="$TMP_DIR/stub-bin"
    mkdir -p "$STUB_BIN"
    cat >"$STUB_BIN/mmdc" <<'STUB'
#!/bin/sh
# Minimal mmdc stub: parse -i INPUT -o OUTPUT and touch the output file.
while [ $# -gt 0 ]; do
    case "$1" in
        -i) INPUT="$2"; shift 2 ;;
        -o) OUTPUT="$2"; shift 2 ;;
        *)  shift ;;
    esac
done
[ -n "$OUTPUT" ] && touch "$OUTPUT"
exit 0
STUB
    chmod +x "$STUB_BIN/mmdc"
    export PATH="$STUB_BIN:$PATH"

    # Build a minimal fixture skills tree that has one skill with a SKILL.md.
    # generate-focus-graph.sh derives SKILLS_DIR from its own BASH_SOURCE:
    #   SKILLS_DIR="${SCRIPT_DIR}/../.."
    # Place the script at $TMP_DIR/skill-graph/scripts/ so SKILLS_DIR = $TMP_DIR.
    SHIM_SCRIPTS="$TMP_DIR/skill-graph/scripts"
    mkdir -p "$SHIM_SCRIPTS"
    # Copy all three scripts (generate-focus-graph.sh calls find-edges.sh and graph-stale.sh).
    cp "$SKILL_DIR/scripts/generate-focus-graph.sh" "$SHIM_SCRIPTS/"
    cp "$SKILL_DIR/scripts/find-edges.sh"           "$SHIM_SCRIPTS/"
    cp "$SKILL_DIR/scripts/graph-stale.sh"           "$SHIM_SCRIPTS/"

    # The script reads categories.md relative to its own SCRIPT_DIR:
    #   CATEGORIES="$SCRIPT_DIR/../references/categories.md"
    # Copy the real categories file into the shim tree.
    mkdir -p "$TMP_DIR/skill-graph/references"
    cp "$SKILL_DIR/references/categories.md" "$TMP_DIR/skill-graph/references/"

    SHIM_SCRIPT="$SHIM_SCRIPTS/generate-focus-graph.sh"

    # Create a fixture skill under TMP_DIR (SKILLS_DIR root) for the graph.
    mkdir -p "$TMP_DIR/myfixture"
    printf '# MyFixture\nNo invocations.\n' >"$TMP_DIR/myfixture/SKILL.md"
}

teardown() {
    rm -rf "$TMP_DIR"
}

# ---------------------------------------------------------------------------
# smoke
# ---------------------------------------------------------------------------

@test "smoke: generate-focus-graph exits 1 with usage when no argument given" {
    run "$BREW_BASH" "$SHIM_SCRIPT"
    # The script uses ${1:?Usage:...} which causes exit 1 on missing arg.
    [ "$status" -ne 0 ]
}

# ---------------------------------------------------------------------------
# behavior
# ---------------------------------------------------------------------------

@test "behavior: generate-focus-graph creates graph.mmd for a known skill" {
    run "$BREW_BASH" "$SHIM_SCRIPT" "myfixture"
    [ "$status" -eq 0 ]
    [ -f "$TMP_DIR/myfixture/assets/graph.mmd" ]
}

@test "behavior: generate-focus-graph emits FOCUS= and NODES= lines" {
    run "$BREW_BASH" "$SHIM_SCRIPT" "myfixture"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^FOCUS=myfixture$'
    printf '%s\n' "$output" | grep -q '^NODES='
}

@test "behavior: exits 1 when SKILL.md is absent for the requested skill" {
    run "$BREW_BASH" "$SHIM_SCRIPT" "nonexistent-skill"
    [ "$status" -ne 0 ]
    [[ "$output" == *"ERROR"* ]] || [[ "$output" == *"not found"* ]]
}
