#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Judge suite for .claude/scripts/check-bash-length.sh — 300-line file cap and
# 50-line function cap (Plan 2026-08-12-bash-and-swift-size-limit-enforcement).
# Each case passes an explicit file list so the suite is hermetic.

setup() {
    SCRIPT="$(git rev-parse --show-toplevel)/.claude/scripts/check-bash-length.sh"
    TMP="$BATS_TEST_TMPDIR"
}

@test "a file over 300 lines fails" {
    {
        echo '#!/opt/homebrew/bin/bash'
        i=2
        while [ "$i" -le 301 ]; do
            echo "# pad $i"
            i=$((i + 1))
        done
    } >"$TMP/long.sh"
    run "$BREW_BASH" "$SCRIPT" "$TMP/long.sh"
    [ "$status" -eq 1 ]
    [[ "$output" == *"File Length Violation"* ]]
}

@test "a function over 50 lines fails" {
    {
        echo '#!/opt/homebrew/bin/bash'
        echo 'oversized_fn() {'
        i=1
        while [ "$i" -le 51 ]; do
            echo "    echo pad-$i"
            i=$((i + 1))
        done
        echo '}'
    } >"$TMP/long-fn.sh"
    run "$BREW_BASH" "$SCRIPT" "$TMP/long-fn.sh"
    [ "$status" -eq 1 ]
    [[ "$output" == *"oversized_fn"* ]]
}

@test "a clean small real script passes" {
    REPO="$(git rev-parse --show-toplevel)"
    run "$BREW_BASH" "$SCRIPT" "$REPO/.claude/scripts/check-scripting-language-policy.sh"
    [ "$status" -eq 0 ]
}

write_pad_file() {
    local path="$1" lines="$2"
    {
        echo '#!/opt/homebrew/bin/bash'
        i=2
        while [ "$i" -le "$lines" ]; do
            echo "# pad $i"
            i=$((i + 1))
        done
    } >"$path"
}

@test "no-args lists tracked sh and bash and is clean after leftover extract" {
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" != *"File Length Violation"* ]]
    [[ "$output" != *"Function Length Violation"* ]]
    grep -Fq "git ls-files '*.sh' '*.bash'" "$SCRIPT"
}

@test "no-args planted over-cap bash fails; clean bash passes; bats not listed" {
    repo="$TMP/gate-repo"
    mkdir -p "$repo"
    git -C "$repo" init -q
    git -C "$repo" config user.email "judge@example.com"
    git -C "$repo" config user.name "judge"
    write_pad_file "$repo/long.sh" 301
    write_pad_file "$repo/long.bash" 301
    write_pad_file "$repo/clean.bash" 10
    write_pad_file "$repo/long.bats" 301
    git -C "$repo" add -A
    orig="$PWD"
    cd "$repo"
    run "$BREW_BASH" "$SCRIPT"
    cd "$orig"
    [ "$status" -eq 1 ]
    [[ "$output" == *"long.sh"* ]]
    [[ "$output" == *"long.bash"* ]]
    [[ "$output" != *"long.bats"* ]]
    [[ "$output" != *"clean.bash"* ]]
    run "$BREW_BASH" "$SCRIPT" "$repo/clean.bash"
    [ "$status" -eq 0 ]
}

@test "git-commit 7b and section 5.11 name staged sh and bash" {
    REPO="$(git rev-parse --show-toplevel)"
    grep -q "\\\\.bash\\$" "$REPO/.claude/skills/git-commit/SKILL.md"
    grep -q "*.bash" "$REPO/.claude/skills/coding-standards/references/bash/01-ScriptDevelopment.md"
}

@test "a function containing a nested { } command-grouping block is not truncated early" {
    {
        echo '#!/opt/homebrew/bin/bash'
        echo 'nested_fn() {'
        echo '    if true; then'
        echo '        {'
        echo '            echo grouped'
        echo '        }'
        echo '    fi'
        i=1
        while [ "$i" -le 46 ]; do
            echo "    echo pad-$i"
            i=$((i + 1))
        done
        echo '}'
    } >"$TMP/nested.sh"
    run "$BREW_BASH" "$SCRIPT" "$TMP/nested.sh"
    [ "$status" -eq 1 ]
    [[ "$output" == *"nested_fn"* ]]
}
