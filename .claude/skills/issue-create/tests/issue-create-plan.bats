#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for issue-create.sh's --kind plan path.
#
# Regression coverage for the stdout-pollution root cause noted out-of-scope in
# git-bug 0e2d247: the --kind plan branch used to run plan-bug.sh import bare
# (its id passed straight through to this script's own stdout) and THEN print
# an unrelated "verified: <slug> present in plan store" diagnostic line also to
# stdout — so every caller capturing `$(issue-create.sh --kind plan ...)`, most
# notably plan-import.sh's import_one, got a multi-line, polluted value instead
# of a clean id. The fix moves the verify diagnostic to stderr so this script's
# stdout contract is exactly one line (the plan-bug id) for both kinds.

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    SKILL_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    SCRIPT="$SKILL_DIR/scripts/issue-create.sh"
    SLUG="2026-07-28-a-fixture-plan"
}

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

setup_repo() {
    TMP="$(mktemp -d)"
    OLD_PWD="$PWD"
    REAL_GIT="$(command -v git)"
    (
        cd "$TMP" || exit 1
        "$REAL_GIT" init -q
        "$REAL_GIT" config user.email t@t.local
        "$REAL_GIT" config user.name "Test Suite"
        "$REAL_GIT" config commit.gpgsign false
        "$REAL_GIT" commit -q --allow-empty -m init
        git bug user new --non-interactive --email t@t.local --name "Test Suite" >/dev/null 2>&1
    )
    cd "$TMP" || return 1
}

teardown_repo() {
    cd "$OLD_PWD" || return 1
    rm -rf "$TMP"
    unset TMP OLD_PWD REAL_GIT
}

write_phases_file() {
    local path="$1"
    printf 'phase-0 not-started\n' >"$path"
}

# ---------------------------------------------------------------------------
# --kind plan stdout contract
# ---------------------------------------------------------------------------

@test "--kind plan: stdout ALONE (not merged with stderr) is exactly one line, the id" {
    # Deliberately does not use bats' `run` — `run` merges stdout+stderr into
    # $output (so a "verified: ..." diagnostic legitimately appears there too,
    # in write order). The real contract this fix protects is stdout in
    # isolation — what a caller doing `id="$(issue-create.sh ...)"` receives.
    gitbug_available || skip "git-bug not installed"
    setup_repo
    pf="$(mktemp)"
    write_phases_file "$pf"
    stdout_only="$("$BREW_BASH" "$SCRIPT" --kind plan --slug "$SLUG" --phases-file "$pf" \
        --release patch --type tooling 2>/dev/null)"
    rm -f "$pf"
    teardown_repo
    [ -n "$stdout_only" ]
    line_count="$(printf '%s\n' "$stdout_only" | wc -l | tr -d ' ')"
    [ "$line_count" -eq 1 ]
    [[ "$stdout_only" != *"verified:"* ]]
}

@test "--kind plan: captured id is a bare hex string usable directly with git bug bug show" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    pf="$(mktemp)"
    write_phases_file "$pf"
    id="$("$BREW_BASH" "$SCRIPT" --kind plan --slug "$SLUG" --phases-file "$pf" \
        --release patch --type tooling)"
    title="$(git bug bug show "$id" --format json | jq -r '.title')"
    rm -f "$pf"
    teardown_repo
    [ -n "$id" ]
    [[ "$id" =~ ^[0-9a-f]+$ ]]
    [ "$title" = "$SLUG" ]
}

@test "--kind plan: verify diagnostic goes to stderr, not stdout" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    pf="$(mktemp)"
    write_phases_file "$pf"
    "$BREW_BASH" "$SCRIPT" --kind plan --slug "$SLUG" --phases-file "$pf" \
        --release patch --type tooling >/tmp/issue-create-plan-stdout.$$ 2>/tmp/issue-create-plan-stderr.$$
    stdout_content="$(cat /tmp/issue-create-plan-stdout.$$)"
    stderr_content="$(cat /tmp/issue-create-plan-stderr.$$)"
    rm -f "$pf" /tmp/issue-create-plan-stdout.$$ /tmp/issue-create-plan-stderr.$$
    teardown_repo
    [[ "$stdout_content" != *"verified:"* ]]
    [[ "$stderr_content" == *"verified: $SLUG present in plan store"* ]]
}
