#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# READY suite for wiki-forest-sync.sh usage-line flags (Wave-2 Phase 23).
# --help / dispatch tests run from the package root so wiki-root.sh can
# resolve MAIN_ROOT/.worktrees/wiki. Production script is not edited.

bats_require_minimum_version 1.5.0

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
SCRIPT="$(cd "$(dirname "$BATS_TEST_FILENAME")/../scripts" && pwd)/wiki-forest-sync.sh"
PACKAGE_ROOT="$(cd "$(dirname "$BATS_TEST_FILENAME")/../../../.." && pwd)"

setup() {
    cd "$PACKAGE_ROOT" || return 1
}

@test "--help documents --cache-only --stubs-only --owner and exits 0" {
    run "$BREW_BASH" "$SCRIPT" --help
    [ "$status" -eq 0 ]
    [[ "$output" == *"--cache-only"* ]]
    [[ "$output" == *"--stubs-only"* ]]
    [[ "$output" == *"--owner"* ]]
}

@test "unknown argument exits 2" {
    run "$BREW_BASH" "$SCRIPT" --not-a-flag
    [ "$status" -eq 2 ]
    [[ "$output" == *"unknown argument"* ]]
}

@test "--owner without a value exits non-zero" {
    run "$BREW_BASH" "$SCRIPT" --owner
    [ "$status" -ne 0 ]
}

@test "--cache-only refresh_cache copies canonical JSON to CACHE" {
    local work canon cache
    work="$(mktemp -d)"
    canon="$work/canonical.json"
    cache="$work/cache.json"
    printf '%s\n' '{"prefixes":["TypeTheory"]}' >"$canon"
    export CANONICAL="$canon" CACHE="$cache" WIKI="$work/wiki" OWNER="test-owner"
    export PREFIXES=(TypeTheory)
    mkdir -p "$WIKI"
    # shellcheck disable=SC1091
    source "$PACKAGE_ROOT/.claude/skills/wiki-maintenance/scripts/lib/wiki-forest-sync-lib.sh"
    refresh_cache
    [ -f "$cache" ]
    grep -q 'TypeTheory' "$cache"
    rm -rf "$work"
}

@test "--stubs-only write_prefix_stubs emits forest-stub pages from a clone" {
    local work clone dest
    work="$(mktemp -d)"
    clone="$work/clone"
    mkdir -p "$clone/Nested"
    printf '%s\n' '# Live page' >"$clone/Nested/Yoneda.md"
    export WIKI="$work/wiki" OWNER="test-owner"
    export PREFIXES=(TypeTheory)
    mkdir -p "$WIKI"
    # shellcheck disable=SC1091
    source "$PACKAGE_ROOT/.claude/skills/wiki-maintenance/scripts/lib/wiki-slug.sh"
    # shellcheck disable=SC1091
    source "$PACKAGE_ROOT/.claude/skills/wiki-maintenance/scripts/lib/wiki-forest-sync-lib.sh"
    write_prefix_stubs TypeTheory "$clone"
    dest="$WIKI/TypeTheory/Nested/Yoneda.md"
    [ -f "$dest" ]
    grep -q 'type: forest-stub' "$dest"
    grep -q 'forest-wiki: TypeTheory' "$dest"
    grep -q 'wiki/Nested-Yoneda' "$dest"
    rm -rf "$work"
}
