#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for `harness sync` (B6) — the two suites `portable-pack`'s deploy machinery
# carried: the plan/dry-run pair, and the write-scope fence.
#
# The fence is the one property worth a test of its own. It is checked twice on
# purpose — once when a job plans a write and again in sync_apply just before the write
# happens — so a job added later cannot smuggle a target past it by constructing the
# path at apply time.

setup() {
    REPO="$(git rev-parse --show-toplevel)"
    HARNESS="$REPO/.claude/bin/harness"
    LIB="$REPO/.claude/libexec/lib/sync-lib.sh"
    TMP="$BATS_TEST_TMPDIR"
}

@test "--dry-run exits 0 and writes nothing" {
    before="$(find "$REPO/.grok" -type f | sort | md5)"
    run "$BREW_BASH" "$HARNESS" sync --dry-run "$REPO"
    [ "$status" -eq 0 ]
    [[ "$output" == *"nothing written"* ]]
    after="$(find "$REPO/.grok" -type f | sort | md5)"
    [ "$before" = "$after" ]
}

@test "--dry-run names the four jobs" {
    run "$BREW_BASH" "$HARNESS" sync --dry-run "$REPO"
    [ "$status" -eq 0 ]
    [[ "$output" == *"job 1"* ]]
    [[ "$output" == *"job 2"* ]]
    [[ "$output" == *"job 3"* ]]
    [[ "$output" == *"job 4"* ]]
}

@test "--dry-run plans the working tree's spec as a project-scope .rhai" {
    run "$BREW_BASH" "$HARNESS" sync --dry-run "$REPO"
    [ "$status" -eq 0 ]
    [[ "$output" == *"$REPO/.grok/workflows/issue-compliance-check.rhai"* ]]
}

@test "the working tree is discovered as a pack even before extraction" {
    run "$BREW_BASH" -c "source '$LIB'; sync_packs '$REPO'"
    [ "$status" -eq 0 ]
    [[ "$output" == *"working-tree"*"project"* ]]
}

@test "the write-scope fence admits the four sanctioned roots" {
    run "$BREW_BASH" -c "source '$LIB'
        sync_fence /r /r/.grok/workflows/a.rhai || exit 1
        sync_fence /r /r/.githooks/pre-commit  || exit 2
        sync_fence /r /r/.claude/scripts/INDEX.md || exit 3
        sync_fence /r \"\$HOME/.grok/workflows/a.rhai\" || exit 4"
    [ "$status" -eq 0 ]
}

@test "the write-scope fence refuses anything else" {
    run "$BREW_BASH" -c "source '$LIB'; sync_fence /r /r/.claude/skills/x/SKILL.md"
    [ "$status" -ne 0 ]
    run "$BREW_BASH" -c "source '$LIB'; sync_fence /r /etc/passwd"
    [ "$status" -ne 0 ]
    run "$BREW_BASH" -c "source '$LIB'; sync_fence /r \"\$HOME/.claude/settings.json\""
    [ "$status" -ne 0 ]
}

@test "sync_apply aborts on a fenced-out target rather than skipping it" {
    run "$BREW_BASH" -c "source '$LIB'
        sync_plan copy /etc/nope /dev/null
        sync_apply /r"
    [ "$status" -ne 0 ]
    [[ "$output" == *"write-scope fence"* ]]
    [ ! -e /etc/nope ]
}

@test "sync rejects an unknown flag with exit 2" {
    run "$BREW_BASH" "$HARNESS" sync --no-such-flag "$REPO"
    [ "$status" -eq 2 ]
}
