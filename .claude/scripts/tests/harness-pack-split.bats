#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for `harness pack split` (B6, Rec F).
#
# The real split is exercised against a small throwaway repo, not this one: a
# filter-repo run over InductiveKeyPath's history would take minutes and prove nothing
# extra. What the throwaway does prove is the two properties that matter — that
# NON-ADJACENT directories both survive (the reason subtree is the wrong tool) and that
# the `.claude/` prefix is renamed away so the pack repo's root IS the pack.

setup() {
    REPO="$(git rev-parse --show-toplevel)"
    HARNESS="$REPO/.claude/bin/harness"
    TMP="$BATS_TEST_TMPDIR"
}

# A tiny repo with a pack spread over two non-adjacent directories, plus a file that
# must NOT come along.
fixture_repo() {
    local root="$TMP/src"
    mkdir -p "$root/.claude/skills/wiki-lint" "$root/.claude/scripts" "$root/.claude/skills/other"
    printf 'lint\n' >"$root/.claude/skills/wiki-lint/SKILL.md"
    printf 'wiki\n' >"$root/.claude/scripts/wiki-root.sh"
    printf 'other\n' >"$root/.claude/skills/other/SKILL.md"
    git -C "$root" init -q
    git -C "$root" -c user.name=t -c user.email=t@t add -A >/dev/null
    git -C "$root" -c user.name=t -c user.email=t@t commit -qm init
    printf '%s\n' "$root"
}

@test "--dry-run lists the matching paths and writes nothing" {
    run "$BREW_BASH" "$HARNESS" pack split --dry-run 'skills/wiki-*' "$TMP/nope"
    [ "$status" -eq 0 ]
    [[ "$output" == *"skills/wiki-audit/SKILL.md"* ]]
    [ ! -e "$TMP/nope" ]
}

@test "--dry-run resolves a pack-relative glob against .claude/" {
    run "$BREW_BASH" "$HARNESS" pack split --dry-run 'skills/wiki-*' "$TMP/nope"
    [ "$status" -eq 0 ]
    [[ "$output" == *".claude/skills/wiki-*"* ]]
    [[ "$output" == *"--path-rename .claude/:"* ]]
}

@test "--dry-run warns when a glob matches nothing" {
    run "$BREW_BASH" "$HARNESS" pack split --dry-run 'skills/no-such-*' "$TMP/nope"
    [ "$status" -eq 0 ]
    [[ "$output" == *"no path matched"* ]]
}

@test "a real split keeps non-adjacent directories and strips .claude/" {
    src="$(fixture_repo)"
    cd "$src"
    run "$BREW_BASH" "$HARNESS" pack split 'skills/wiki-*' 'scripts/wiki-*.sh' "$TMP/out"
    [ "$status" -eq 0 ]
    [ -f "$TMP/out/skills/wiki-lint/SKILL.md" ]
    [ -f "$TMP/out/scripts/wiki-root.sh" ]
    [ ! -e "$TMP/out/skills/other" ]
    [ ! -d "$TMP/out/.claude" ]
}

@test "a real split carries history and drops the origin remote" {
    src="$(fixture_repo)"
    cd "$src"
    run "$BREW_BASH" "$HARNESS" pack split 'skills/wiki-*' "$TMP/out2"
    [ "$status" -eq 0 ]
    run git -C "$TMP/out2" log --oneline
    [ "$status" -eq 0 ]
    [ -n "$output" ]
    run git -C "$TMP/out2" remote
    [ -z "$output" ]
}

@test "split refuses an existing destination" {
    src="$(fixture_repo)"
    mkdir -p "$TMP/taken"
    cd "$src"
    run "$BREW_BASH" "$HARNESS" pack split 'skills/wiki-*' "$TMP/taken"
    [ "$status" -eq 1 ]
    [[ "$output" == *"already exists"* ]]
}

@test "pack add|rm|list fail loudly rather than silently" {
    run "$BREW_BASH" "$HARNESS" pack list
    [ "$status" -eq 2 ]
    [[ "$output" == *"not implemented"* ]]
}
