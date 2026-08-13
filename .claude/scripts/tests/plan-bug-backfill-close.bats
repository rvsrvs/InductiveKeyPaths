#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/plan-bug-backfill-close.sh and plan-bug-verify.sh —
# the landed ⇒ closed back-fill + invariant (Plan
# 2026-07-30-plan-tracking-store-health-and-shell-safety-hardening, Phase 1;
# bug 8001ee5, Decision Log D1).
#
# Every case runs against a HERMETIC git-bug repo with a `git` PATH shim whose
# `push`/`fetch` are local no-ops (no network), exactly as plan-bug.bats does. The
# suite skips cleanly on a host without git-bug.
#
# Coverage (Phase 1 Step 5):
#   - a landed-open kind:plan bug is CLOSED by the back-fill;
#   - a non-landed open plan is LEFT OPEN;
#   - a non-plan (kind:bug) landed bug is untouched;
#   - a re-run is an idempotent no-op;
#   - the invariant passes after back-fill and FAILS on a seeded landed-but-open bug.

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    BACKFILL="$ROOT/.claude/scripts/plan-bug-backfill-close.sh"
    VERIFY="$ROOT/.claude/scripts/plan-bug-verify.sh"
    LABELS="$ROOT/.claude/scripts/plan-labels.sh"
}

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 || { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# A hermetic repo with a configured git-bug user and a `git` shim on PATH whose
# `push`/`fetch` are local no-ops. Forwards every other subcommand (incl. `git bug`)
# to the real git.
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
    mkdir "$TMP/bin"
    cat >"$TMP/bin/git" <<SHIM
#!/usr/bin/env bash
if [[ "\$1" == push || "\$1" == fetch ]]; then exit 0; fi
exec "$REAL_GIT" "\$@"
SHIM
    chmod +x "$TMP/bin/git"
    PATH="$TMP/bin:$OLD_PATH"
    cd "$TMP" || return 1
}

teardown_repo() {
    cd "$OLD_PWD" || return 1
    PATH="$OLD_PATH"
    rm -rf "$TMP"
    unset TMP OLD_PWD OLD_PATH REAL_GIT
}

# new_plan_bug <title> [label...] — create a bug and stamp the given labels; echo id.
new_plan_bug() {
    local title="$1"
    shift
    local id
    id="$(git bug bug new --non-interactive -t "$title" -m body | head -n1 | awk '{print $1}')"
    [[ -n "$id" ]] || return 1
    [[ $# -gt 0 ]] && git bug bug label new "$id" "$@" >/dev/null
    printf '%s' "$id"
}

status_of() {
    git bug bug show "$1" --field status
}

# =========================================================================
# Argument / help guards (no git-bug needed)
# =========================================================================

@test "backfill: unknown argument → exit 1" {
    run "$BREW_BASH" "$BACKFILL" --frobnicate
    [ "$status" -eq 1 ]
}

@test "backfill: non-numeric --timeout → exit 1" {
    run "$BREW_BASH" "$BACKFILL" --timeout abc
    [ "$status" -eq 1 ]
}

@test "verify: unknown subcommand → exit 1" {
    run "$BREW_BASH" "$VERIFY" frobnicate
    [ "$status" -eq 1 ]
}

@test "verify: no subcommand → usage, exit 1" {
    run "$BREW_BASH" "$VERIFY"
    [ "$status" -eq 1 ]
}

# =========================================================================
# Back-fill behaviour against a hermetic store
# =========================================================================

@test "backfill closes a landed-open plan-bug" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(new_plan_bug "landed plan" kind:plan landed:0.1.0)"
    run "$BREW_BASH" "$BACKFILL"
    st="$(status_of "$id")"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"CLOSED=${id}"* ]]
    [ "$st" = "closed" ]
}

@test "backfill leaves a non-landed open plan-bug open" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(new_plan_bug "in-progress plan" kind:plan)"
    run "$BREW_BASH" "$BACKFILL"
    st="$(status_of "$id")"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" != *"CLOSED=${id}"* ]]
    [ "$st" = "open" ]
}

@test "backfill does not touch a non-plan (kind:bug) landed bug" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    # A kind:bug carrying a landed:-shaped label must NOT be closed by the plan
    # back-fill — it is not a kind:plan bug.
    id="$(new_plan_bug "a real bug" kind:bug landed:9.9.9)"
    run "$BREW_BASH" "$BACKFILL"
    st="$(status_of "$id")"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" != *"CLOSED=${id}"* ]]
    [ "$st" = "open" ]
}

@test "backfill re-run is an idempotent no-op" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(new_plan_bug "landed plan" kind:plan landed:0.1.0)"
    "$BREW_BASH" "$BACKFILL" >/dev/null
    run "$BREW_BASH" "$BACKFILL"
    st="$(status_of "$id")"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"nothing to close"* ]]
    [ "$st" = "closed" ]
}

@test "backfill --dry-run reports but does not close" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(new_plan_bug "landed plan" kind:plan landed:0.1.0)"
    run "$BREW_BASH" "$BACKFILL" --dry-run
    st="$(status_of "$id")"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"WOULD-CLOSE=${id}"* ]]
    [[ "$output" == *"(dry-run)"* ]]
    [ "$st" = "open" ]
}

@test "backfill --one closes exactly one bug; a second --one on it is a SKIP" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(new_plan_bug "landed plan" kind:plan landed:0.1.0)"
    run "$BREW_BASH" "$BACKFILL" --one "$id"
    first_status="$status"
    first_out="$output"
    run "$BREW_BASH" "$BACKFILL" --one "$id"
    st="$(status_of "$id")"
    teardown_repo
    [ "$first_status" -eq 0 ]
    [[ "$first_out" == *"CLOSED=${id}"* ]]
    [ "$status" -eq 0 ]
    [[ "$output" == *"SKIP=${id}"* ]]
    [ "$st" = "closed" ]
}

# =========================================================================
# The landed ⇒ closed invariant
# =========================================================================

@test "verify passes after back-fill closes all landed plans" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    new_plan_bug "landed A" kind:plan landed:0.1.0 >/dev/null
    new_plan_bug "landed B" kind:plan landed:0.2.0 >/dev/null
    new_plan_bug "open in-progress" kind:plan >/dev/null
    "$BREW_BASH" "$BACKFILL" >/dev/null
    run "$BREW_BASH" "$VERIFY" landed-implies-closed
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"landed ⇒ closed holds"* ]]
}

@test "verify FAILS on a seeded landed-but-open plan-bug" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(new_plan_bug "landed but never closed" kind:plan landed:0.3.0)"
    run "$BREW_BASH" "$VERIFY" landed-implies-closed
    teardown_repo
    [ "$status" -eq 1 ]
    [[ "$output" == *"VIOLATION=${id}"* ]]
}
