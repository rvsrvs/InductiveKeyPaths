#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for `harness doctor` (B6) — .claude/libexec/harness-doctor.sh and its four libs.
#
# The load-bearing test is the NEGATIVE CONTROL for --cycles: the step page's own
# "done when" says "deliberately re-add a core -> meta ref and it exits 1", and a cycle
# check that cannot be made to fail is not a cycle check. It is run against a COPY of
# the tree, not the tree, so a failing test cannot leave the repo dirty.

setup() {
    REPO="$(git rev-parse --show-toplevel)"
    HARNESS="$REPO/.claude/bin/harness"
    TMP="$BATS_TEST_TMPDIR"
}

# A throwaway tree with just enough shape for the graph checks: two skills in two
# packs, and the declared DAG.
fixture_tree() {
    local root="$TMP/tree"
    mkdir -p "$root/.claude/harness" "$root/.claude/skills/lower" "$root/.claude/skills/upper"
    cp "$REPO/.claude/harness/pack-graph.yaml" "$root/.claude/harness/"
    printf -- '---\nname: lower\nmetadata:\n  tier: t\n  pack: core\n  invocation: discovered\n---\n' \
        >"$root/.claude/skills/lower/SKILL.md"
    printf -- '---\nname: upper\nmetadata:\n  tier: t\n  pack: meta\n  invocation: discovered\n---\n' \
        >"$root/.claude/skills/upper/SKILL.md"
    printf '%s\n' "$root"
}

@test "doctor --cycles is clean on the current tree" {
    run "$BREW_BASH" "$HARNESS" doctor --cycles "$REPO"
    [ "$status" -eq 0 ]
    [[ "$output" == *"none inverted"* ]]
}

@test "doctor --cycles fails on a re-added core -> meta reference" {
    root="$(fixture_tree)"
    printf 'See `.claude/skills/upper/scripts/x.sh`.\n' >>"$root/.claude/skills/lower/SKILL.md"
    run "$BREW_BASH" "$HARNESS" doctor --cycles "$root"
    [ "$status" -eq 1 ]
    [[ "$output" == *"inversion: core -> meta"* ]]
}

@test "doctor --cycles permits a sibling edge in the other direction" {
    root="$(fixture_tree)"
    printf 'See `.claude/skills/lower/scripts/x.sh`.\n' >>"$root/.claude/skills/upper/SKILL.md"
    run "$BREW_BASH" "$HARNESS" doctor --cycles "$root"
    [ "$status" -eq 0 ]
}

@test "doctor --cycles reports a cyclic declared graph" {
    root="$(fixture_tree)"
    printf 'packs:\n  core: [meta]\n  meta: [core]\n' >"$root/.claude/harness/pack-graph.yaml"
    run "$BREW_BASH" "$HARNESS" doctor --cycles "$root"
    [ "$status" -eq 1 ]
    [[ "$output" == *"is cyclic"* ]]
}

@test "doctor --invocation flags a skill missing an axis" {
    root="$(fixture_tree)"
    printf -- '---\nname: naked\n---\n' >"$root/.claude/skills/lower/SKILL.md"
    run "$BREW_BASH" "$HARNESS" doctor --invocation "$root"
    [ "$status" -eq 1 ]
    [[ "$output" == *"has no metadata.pack"* ]]
}

@test "doctor --interpreter flags a hardcoded shebang" {
    root="$(fixture_tree)"
    git -C "$root" init -q
    printf '#!/opt/homebrew/bin/bash\ntrue\n' >"$root/.claude/scripts-x.sh"
    git -C "$root" add -A >/dev/null
    run "$BREW_BASH" "$HARNESS" doctor --interpreter "$root"
    [ "$status" -eq 1 ]
    [[ "$output" == *"not '#!/usr/bin/env bash'"* ]]
}

@test "doctor --strict promotes warnings to findings" {
    run "$BREW_BASH" "$HARNESS" doctor --qualified --strict "$REPO"
    [ "$status" -eq 1 ]
    run "$BREW_BASH" "$HARNESS" doctor --qualified "$REPO"
    [ "$status" -eq 0 ]
}

@test "doctor rejects an unknown flag with exit 2" {
    run "$BREW_BASH" "$HARNESS" doctor --no-such-check "$REPO"
    [ "$status" -eq 2 ]
}

@test "doctor --list names every check" {
    run "$BREW_BASH" "$HARNESS" doctor --list
    [ "$status" -eq 0 ]
    [[ "$output" == *"cycles"* ]]
    [[ "$output" == *"sync-drift"* ]]
}

@test "the whole aggregate is clean on the current tree" {
    run "$BREW_BASH" "$HARNESS" doctor "$REPO"
    [ "$status" -eq 0 ]
    [[ "$output" == *"0 finding(s)"* ]]
}
