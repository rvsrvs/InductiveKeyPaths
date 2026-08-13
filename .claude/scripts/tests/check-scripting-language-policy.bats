#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/check-scripting-language-policy.sh — the deterministic
# scripting-language-policy guard (Plan 2026-07-30-coding-standards-split, Phase 11).
# Asserts the guard FAILS on a planted `.js` outside `.claude/workflows/`, a planted
# `.py`/`.pl`, and a shell script missing the bash-5 shebang; and PASSES on a clean
# tree (design doc criterion 5). Each case passes an explicit file list so the test
# is hermetic and does not depend on the repo's tracked set.

setup() {
    SCRIPT="$(git rev-parse --show-toplevel)/.claude/scripts/check-scripting-language-policy.sh"
    TMP="$BATS_TEST_TMPDIR"
}

@test "a .js outside .claude/workflows/ fails" {
    printf 'const x = 1\n' >"$TMP/tool.js"
    run "$BREW_BASH" "$SCRIPT" "$TMP/tool.js"
    [ "$status" -eq 1 ]
    [[ "$output" == *"harness-only"* ]]
}

@test "a .js under .claude/workflows/ passes" {
    # The guard cd's to the repo root and matches repo-relative paths (as git-commit
    # feeds it from `git diff --cached --name-only`). Use a real shipped harness file
    # so the repo-relative harness path resolves under the guard's cwd.
    REPO="$(git rev-parse --show-toplevel)"
    harness="$(cd "$REPO" && ls .claude/workflows/*.js | head -1)"
    run "$BREW_BASH" "$SCRIPT" "$harness"
    [ "$status" -eq 0 ]
}

@test "a planted .py fails" {
    printf 'print("hi")\n' >"$TMP/tool.py"
    run "$BREW_BASH" "$SCRIPT" "$TMP/tool.py"
    [ "$status" -eq 1 ]
    [[ "$output" == *"Interpreter not permitted"* ]]
}

@test "a planted .pl fails" {
    printf 'print "hi";\n' >"$TMP/tool.pl"
    run "$BREW_BASH" "$SCRIPT" "$TMP/tool.pl"
    [ "$status" -eq 1 ]
    [[ "$output" == *"Interpreter not permitted"* ]]
}

@test "a .sh missing the bash-5 shebang fails" {
    printf '#!/bin/bash\necho hi\n' >"$TMP/bad.sh"
    run "$BREW_BASH" "$SCRIPT" "$TMP/bad.sh"
    [ "$status" -eq 1 ]
    [[ "$output" == *"bash-5 shebang"* ]]
}

@test "a .sh with the correct bash-5 shebang passes" {
    printf '#!/opt/homebrew/bin/bash\necho hi\n' >"$TMP/good.sh"
    run "$BREW_BASH" "$SCRIPT" "$TMP/good.sh"
    [ "$status" -eq 0 ]
}

@test "an extension-less shell script missing the shebang fails" {
    printf '#!/bin/bash\necho hi\n' >"$TMP/runner"
    run "$BREW_BASH" "$SCRIPT" "$TMP/runner"
    [ "$status" -eq 1 ]
    [[ "$output" == *"bash-5 shebang"* ]]
}

@test "a clean file set passes" {
    printf '#!/opt/homebrew/bin/bash\necho hi\n' >"$TMP/a.sh"
    printf '# doc\n' >"$TMP/b.md"
    REPO="$(git rev-parse --show-toplevel)"
    harness="$(cd "$REPO" && ls .claude/workflows/*.js | head -1)"
    run "$BREW_BASH" "$SCRIPT" "$TMP/a.sh" "$TMP/b.md" "$harness"
    [ "$status" -eq 0 ]
}

@test "empty file set is a no-op pass on a nonexistent path" {
    run "$BREW_BASH" "$SCRIPT" "$TMP/does-not-exist.sh"
    [ "$status" -eq 0 ]
}

@test "the shipped guard itself satisfies the policy (dogfood)" {
    REPO="$(git rev-parse --show-toplevel)"
    run "$BREW_BASH" "$SCRIPT" ".claude/scripts/check-scripting-language-policy.sh"
    [ "$status" -eq 0 ]
}

@test "the default whole-repo scan passes (docs/ DocC output is pruned)" {
    # No-arg mode scans the tracked set minus generated/vendored prune prefixes
    # (docs/ is the Swift-DocC static site). The authored repo must satisfy the policy.
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
}

@test "an explicit docs/ .js path is still flagged (prune is default-scan-only)" {
    # The prune applies only to the default git ls-files scan; an explicit path
    # argument is checked literally, so a generated docs/ .js still fails when named.
    # Use a real tracked docs/ asset so the guard's file-existence check passes and
    # the literal harness-only check runs.
    REPO="$(git rev-parse --show-toplevel)"
    docjs="$(cd "$REPO" && ls docs/js/*.js 2>/dev/null | head -1)"
    if [ -z "$docjs" ]; then skip "no docs/js/*.js present"; fi
    run "$BREW_BASH" "$SCRIPT" "$docjs"
    [ "$status" -eq 1 ]
    [[ "$output" == *"harness-only"* ]]
}
