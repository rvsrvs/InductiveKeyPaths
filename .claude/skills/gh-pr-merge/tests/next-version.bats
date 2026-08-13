#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for gh-pr-merge/scripts/next-version.sh — the land-time version algebra
# (Plan 3.2 Phase 1). Computes the next semver tag from a bump kind and the
# current max tag, with a deterministic --current injection for tests.
load 'lib/test-utils.bash'
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

NEXT_VERSION="${_GH_PR_MERGE_DIR}/scripts/next-version.sh"

# ---------------------------------------------------------------------------
# --current injection: deterministic bumps (no git needed)
# ---------------------------------------------------------------------------

@test "minor bump of 0.3.0 → 0.4.0" {
    run "$BREW_BASH" "$NEXT_VERSION" --bump minor --current 0.3.0
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" VERSION_TAG)" = "0.4.0" ]
}

@test "patch bump of 0.3.0 → 0.3.1" {
    run "$BREW_BASH" "$NEXT_VERSION" --bump patch --current 0.3.0
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" VERSION_TAG)" = "0.3.1" ]
}

@test "major bump of 0.3.0 → 1.0.0" {
    run "$BREW_BASH" "$NEXT_VERSION" --bump major --current 0.3.0
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" VERSION_TAG)" = "1.0.0" ]
}

# ---------------------------------------------------------------------------
# Carry cases: two-digit minor / patch components
# ---------------------------------------------------------------------------

@test "minor bump carries into two digits: 0.9.0 → 0.10.0" {
    run "$BREW_BASH" "$NEXT_VERSION" --bump minor --current 0.9.0
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" VERSION_TAG)" = "0.10.0" ]
}

@test "patch bump carries into two digits: 0.3.9 → 0.3.10" {
    run "$BREW_BASH" "$NEXT_VERSION" --bump patch --current 0.3.9
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" VERSION_TAG)" = "0.3.10" ]
}

@test "minor bump resets patch to 0: 0.3.7 → 0.4.0" {
    run "$BREW_BASH" "$NEXT_VERSION" --bump minor --current 0.3.7
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" VERSION_TAG)" = "0.4.0" ]
}

@test "major bump resets minor and patch to 0: 1.4.7 → 2.0.0" {
    run "$BREW_BASH" "$NEXT_VERSION" --bump major --current 1.4.7
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" VERSION_TAG)" = "2.0.0" ]
}

# ---------------------------------------------------------------------------
# --current absent: fall back to git tag state (empty-tag base → 0.0.0)
# ---------------------------------------------------------------------------

@test "no --current, empty-tag repo: minor bump uses 0.0.0 base → 0.1.0" {
    tmp="$(mktemp -d)"
    (
        cd "$tmp"
        git init --quiet
        git config user.email t@t.t
        git config user.name t
        git commit --quiet --allow-empty -m init
        # No version tags exist → CURRENT falls back to 0.0.0.
        run "$BREW_BASH" "$NEXT_VERSION" --bump minor
        [ "$status" -eq 0 ]
        [ "$(emitted "$output" VERSION_TAG)" = "0.1.0" ]
    )
    rm -rf "$tmp"
}

@test "no --current, tagged repo: patch bump uses max tag → 1.2.4" {
    tmp="$(mktemp -d)"
    (
        cd "$tmp"
        git init --quiet
        git config user.email t@t.t
        git config user.name t
        git commit --quiet --allow-empty -m init
        git tag 1.2.3
        git tag 1.2.4
        git tag 0.9.0
        run "$BREW_BASH" "$NEXT_VERSION" --bump patch
        [ "$status" -eq 0 ]
        [ "$(emitted "$output" VERSION_TAG)" = "1.2.5" ]
    )
    rm -rf "$tmp"
}

# ---------------------------------------------------------------------------
# Bad input: non-zero exit with a message
# ---------------------------------------------------------------------------

@test "invalid --bump exits 1" {
    run "$BREW_BASH" "$NEXT_VERSION" --bump sideways --current 0.3.0
    [ "$status" -eq 1 ]
    [[ "$output" == *"--bump must be major|minor|patch"* ]]
}

@test "missing --bump exits 1" {
    run "$BREW_BASH" "$NEXT_VERSION" --current 0.3.0
    [ "$status" -eq 1 ]
    [[ "$output" == *"--bump must be major|minor|patch"* ]]
}

@test "unparseable --current exits 1" {
    run "$BREW_BASH" "$NEXT_VERSION" --bump minor --current 1.2
    [ "$status" -eq 1 ]
    [[ "$output" == *"unparseable current version"* ]]
}

@test "unknown argument exits 1" {
    run "$BREW_BASH" "$NEXT_VERSION" --bump minor --bogus x
    [ "$status" -eq 1 ]
    [[ "$output" == *"unknown argument"* ]]
}
