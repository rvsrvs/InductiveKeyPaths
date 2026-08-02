#!/usr/bin/env bats
# plan-assert-gitbug.sh — exit 0 / 1 / 2 hard-gate contract
# (Plan 2026-08-02-hard-gate-new-plans-into-git-bug-store, Phase 1).

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    ASSERT="$ROOT/.claude/scripts/plan-assert-gitbug.sh"
    SLUG="2026-07-28-a-fixture-plan"
}

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 || { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# Hermetic repo: symlink real .claude/scripts so resolve finds siblings; fixture
# owns the git-bug store and plans/.
setup_repo() {
    TMP="$(mktemp -d)"
    OLD_PWD="$PWD"
    OLD_PATH="$PATH"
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
    mkdir -p "$TMP/.claude" "$TMP/plans"
    ln -s "$ROOT/.claude/scripts" "$TMP/.claude/scripts"
    ln -s "$ROOT/.claude/skills" "$TMP/.claude/skills"
    mkdir "$TMP/bin"
    cat >"$TMP/bin/git" <<SHIM
#!/usr/bin/env bash
if [[ "\$1" == push || "\$1" == fetch ]]; then exit 0; fi
exec "$REAL_GIT" "\$@"
SHIM
    chmod +x "$TMP/bin/git"
    PATH="$TMP/bin:$OLD_PATH"
    cd "$TMP" || return 1
    PLANBUG="$TMP/.claude/scripts/plan-bug.sh"
    ASSERT_LOCAL="$TMP/.claude/scripts/plan-assert-gitbug.sh"
}

teardown_repo() {
    cd "$OLD_PWD" || return 1
    PATH="$OLD_PATH"
    rm -rf "$TMP"
    unset TMP OLD_PWD OLD_PATH REAL_GIT PLANBUG ASSERT_LOCAL
}

make_plan_bug() {
    local id
    id="$("$BREW_BASH" "$PLANBUG" new --slug "$SLUG" --title "A fixture plan" \
        --type tooling --release patch --body "overview")"
    "$BREW_BASH" "$PLANBUG" phase-add --plan "$id" --node phase-0 --body "## Goal"$'\n'"Only."
    printf '%s' "$id"
}

# =========================================================================
# Argument / parse guards (no git-bug needed)
# =========================================================================

@test "assert with no arg → usage, exit 1" {
    run "$BREW_BASH" "$ASSERT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"Usage:"* ]]
}

@test "assert a malformed label → exit 1" {
    run "$BREW_BASH" "$ASSERT" "Not A Plan Id"
    [ "$status" -eq 1 ]
}

@test "assert unknown option → exit 1" {
    run "$BREW_BASH" "$ASSERT" --nope "$SLUG"
    [ "$status" -eq 1 ]
}

# =========================================================================
# Hard-gate: SOURCE=file → exit 2; --allow-file softens to 0
# =========================================================================

@test "assert Dewey label → exit 2 (SOURCE=file by design)" {
    run "$BREW_BASH" "$ASSERT" 2.5
    [ "$status" -eq 2 ]
    [[ "$output" == *"hard-gate failure"* ]]
}

@test "assert Dewey with --allow-file → exit 0" {
    run "$BREW_BASH" "$ASSERT" --allow-file 2.5
    [ "$status" -eq 0 ]
}

@test "assert un-imported date-slug → exit 2" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    run "$BREW_BASH" "$ASSERT_LOCAL" "$SLUG"
    local st=$status out=$output
    teardown_repo
    [ "$st" -eq 2 ]
    [[ "$out" == *"hard-gate failure"* ]]
}

@test "assert un-imported date-slug with --allow-file → exit 0" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    run "$BREW_BASH" "$ASSERT_LOCAL" --allow-file "$SLUG"
    local st=$status
    teardown_repo
    [ "$st" -eq 0 ]
}

# =========================================================================
# Happy path: imported plan → exit 0
# =========================================================================

@test "assert imported date-slug → exit 0 (SOURCE=gitbug)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    make_plan_bug >/dev/null
    run "$BREW_BASH" "$ASSERT_LOCAL" "$SLUG"
    local st=$status
    teardown_repo
    [ "$st" -eq 0 ]
}
