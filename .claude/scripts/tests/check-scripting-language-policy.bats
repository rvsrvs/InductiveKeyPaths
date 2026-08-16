#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/check-scripting-language-policy.sh — the deterministic
# scripting-language-policy guard (Plan 2026-07-30-coding-standards-split, Phase 11).
# Asserts the guard FAILS on a planted `.js` outside `.claude/workflows/`, a planted
# `.py`/`.pl`, and a shell script missing the shebang or the bash-5 guard preamble; and
# PASSES on a clean tree (design doc criterion 5). Facet (a)'s three clauses each get a
# negative case. Each case passes an explicit file list so the test
# is hermetic and does not depend on the repo's tracked set.

setup() {
    SCRIPT="$(git rev-parse --show-toplevel)/.claude/scripts/check-scripting-language-policy.sh"
    TMP="$BATS_TEST_TMPDIR"
}

# Write a policy-clean shell file: the required shebang, then the bash-5 guard
# preamble verbatim, then a body. Facet (a) is three clauses and every positive case
# below needs all three, so they are produced in one place.
write_guarded() {
    local path="$1"
    cat >"$path" <<'GUARDED'
#!/usr/bin/env bash
# Re-exec under bash 5+ if PATH resolved an older bash (hooks/MCP can carry a stripped PATH).
if ((BASH_VERSINFO[0] < 5)); then
    # shellcheck disable=SC2016  # ${BASH_VERSINFO[0]} expands in the probed shell, not here.
    for _b in $(command -v -a bash 2>/dev/null) /opt/homebrew/bin/bash /usr/local/bin/bash; do
        [ -x "$_b" ] || continue
        _v=$("$_b" -c 'echo ${BASH_VERSINFO[0]}' 2>/dev/null) || continue
        [ "${_v:-0}" -ge 5 ] && exec "$_b" "$0" "$@"
    done
    echo "requires bash 5+ (found $BASH_VERSION; none on PATH or either Homebrew prefix)" >&2
    exit 78
fi
echo hi
GUARDED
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

@test "a .sh with the wrong shebang fails (clause a1)" {
    printf '#!/bin/bash\necho hi\n' >"$TMP/bad.sh"
    run "$BREW_BASH" "$SCRIPT" "$TMP/bad.sh"
    [ "$status" -eq 1 ]
    [[ "$output" == *"Wrong shebang"* ]]
}

@test "the old hardcoded brew shebang now fails (clause a1)" {
    printf '#!/opt/homebrew/bin/bash\necho hi\n' >"$TMP/old.sh"
    run "$BREW_BASH" "$SCRIPT" "$TMP/old.sh"
    [ "$status" -eq 1 ]
    [[ "$output" == *"Wrong shebang"* ]]
}

@test "the right shebang with no guard preamble fails (clause a2)" {
    printf '#!/usr/bin/env bash\nset -euo pipefail\necho hi\n' >"$TMP/noguard.sh"
    run "$BREW_BASH" "$SCRIPT" "$TMP/noguard.sh"
    [ "$status" -eq 1 ]
    [[ "$output" == *"guard preamble does not precede the first executable line"* ]]
}

@test "an altered guard preamble fails (clause a2)" {
    write_guarded "$TMP/tampered.sh"
    # One character of the guard changed: the gate compares it verbatim.
    "$BREW_BASH" -c "sed -i '' 's/exit 78/exit 79/' '$TMP/tampered.sh'"
    run "$BREW_BASH" "$SCRIPT" "$TMP/tampered.sh"
    [ "$status" -eq 1 ]
    [[ "$output" == *"guard preamble differs"* ]]
}

@test "a guard preceded by an executable line fails (clause a3)" {
    write_guarded "$TMP/late.sh"
    "$BREW_BASH" -c "sed -i '' '1a\\
set -e
' '$TMP/late.sh'"
    run "$BREW_BASH" "$SCRIPT" "$TMP/late.sh"
    [ "$status" -eq 1 ]
    [[ "$output" == *"does not precede the first executable line"* ]]
}

@test "a guard preceded only by the header comment block passes (clause a3)" {
    write_guarded "$TMP/headered.sh"
    "$BREW_BASH" -c "sed -i '' '1a\\
# when: a header comment block may precede the guard
' '$TMP/headered.sh'"
    run "$BREW_BASH" "$SCRIPT" "$TMP/headered.sh"
    [ "$status" -eq 0 ]
}

@test "a .sh with the shebang and the guard preamble passes" {
    write_guarded "$TMP/good.sh"
    run "$BREW_BASH" "$SCRIPT" "$TMP/good.sh"
    [ "$status" -eq 0 ]
}

@test "an extension-less shell script missing the guard fails" {
    printf '#!/bin/bash\necho hi\n' >"$TMP/runner"
    run "$BREW_BASH" "$SCRIPT" "$TMP/runner"
    [ "$status" -eq 1 ]
    [[ "$output" == *"Wrong shebang"* ]]
}

@test "a clean file set passes" {
    write_guarded "$TMP/a.sh"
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
