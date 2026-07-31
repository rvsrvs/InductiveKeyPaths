#!/usr/bin/env bats
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/plan-bug-enumerate.sh — the reliable, kind-scoped
# ref-based enumeration of the git-bug store (Plan
# 2026-07-30-plan-tracking-store-health-and-shell-safety-hardening, Phase 2;
# bug aaf8251, Decision Log D3/D6).
#
# Every case runs against a HERMETIC git-bug repo with a `git` PATH shim whose
# `push`/`fetch` are local no-ops (no network), exactly as plan-bug.bats and
# plan-bug-backfill-close.bats do. The suite skips cleanly without git-bug.
#
# Coverage (Phase 2 Step 5):
#   - every seeded bug is enumerated from refs (no dependence on the bleve index);
#   - --kind bug excludes a seeded kind:plan bug (and vice versa) — the D6 contract;
#   - --label further restricts to bugs carrying the exact label;
#   - a seeded kindless bug is flagged under --strict (and exit 2), silent otherwise;
#   - a dual-kind bug is flagged under --strict;
#   - runs under the store lock without deadlock.

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    ENUM="$ROOT/.claude/scripts/plan-bug-enumerate.sh"
}

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 || { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# A hermetic repo with a configured git-bug user and a `git` shim on PATH whose
# `push`/`fetch` are local no-ops. Forwards every other subcommand to the real git.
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

# new_bug <title> [label...] — create a bug and stamp the given labels; echo id.
new_bug() {
    local title="$1"
    shift
    local id
    id="$(git bug bug new --non-interactive -t "$title" -m body | head -n1 | awk '{print $1}')"
    [[ -n "$id" ]] || return 1
    [[ $# -gt 0 ]] && git bug bug label new "$id" "$@" >/dev/null
    printf '%s' "$id"
}

# =========================================================================
# Argument / help guards (no git-bug needed)
# =========================================================================

@test "enumerate: unknown argument → exit 1" {
    run "$BREW_BASH" "$ENUM" --frobnicate
    [ "$status" -eq 1 ]
}

@test "enumerate: bad --kind → exit 1" {
    run "$BREW_BASH" "$ENUM" --kind widget
    [ "$status" -eq 1 ]
}

@test "enumerate: --help → usage, exit 1" {
    run "$BREW_BASH" "$ENUM" --help
    [ "$status" -eq 1 ]
}

# =========================================================================
# Enumeration behaviour against a hermetic store
# =========================================================================

@test "enumerate lists every seeded bug from refs" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    p="$(new_bug "a plan" kind:plan slug:2026-07-30-x)"
    b="$(new_bug "a bug" kind:bug)"
    run "$BREW_BASH" "$ENUM"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"$p"* ]]
    [[ "$output" == *"$b"* ]]
}

@test "enumerate --kind bug excludes a kind:plan bug" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    p="$(new_bug "a plan" kind:plan)"
    b="$(new_bug "a bug" kind:bug)"
    run "$BREW_BASH" "$ENUM" --kind bug
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"$b"* ]]
    [[ "$output" != *"$p"* ]]
}

@test "enumerate --kind plan excludes a kind:bug bug (delineation is symmetric)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    p="$(new_bug "a plan" kind:plan)"
    b="$(new_bug "a bug" kind:bug)"
    run "$BREW_BASH" "$ENUM" --kind plan
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"$p"* ]]
    [[ "$output" != *"$b"* ]]
}

@test "enumerate --label restricts to bugs carrying the exact label" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    landed="$(new_bug "landed plan" kind:plan landed:0.1.0)"
    open="$(new_bug "open plan" kind:plan)"
    run "$BREW_BASH" "$ENUM" --kind plan --label landed:0.1.0
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"$landed"* ]]
    [[ "$output" != *"$open"* ]]
}

@test "enumerate emits a stable TSV: id, status, labels-csv, title" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    # `git bug bug new` returns the SHORT id; enumerate emits the full ref id, which
    # begins with the short id — so the id column is asserted by prefix.
    short="$(new_bug "plan title" kind:plan slug:2026-07-30-y)"
    run "$BREW_BASH" "$ENUM" --kind plan
    teardown_repo
    [ "$status" -eq 0 ]
    # One row, tab-delimited: <id>\t<status>\t<labels>\t<title>
    line="$output"
    col1="$(printf '%s' "$line" | cut -f1)"
    col2="$(printf '%s' "$line" | cut -f2)"
    col4="$(printf '%s' "$line" | cut -f4)"
    [[ "$col1" == "$short"* ]]
    [ "$col2" = "open" ]
    [ "$col4" = "plan title" ]
    # labels column (col3) carries both discriminator and slug, comma-joined.
    [[ "$(printf '%s' "$line" | cut -f3)" == *"kind:plan"* ]]
    [[ "$(printf '%s' "$line" | cut -f3)" == *"slug:2026-07-30-y"* ]]
}

# =========================================================================
# Delineation violations under --strict (D6)
# =========================================================================

@test "enumerate --strict flags a kindless bug and exits 2" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    kindless="$(new_bug "no discriminator")"
    run "$BREW_BASH" "$ENUM" --strict
    teardown_repo
    [ "$status" -eq 2 ]
    [[ "$output" == *"DELINEATION-VIOLATION=${kindless}"* ]]
    [[ "$output" == *"no kind: discriminator"* ]]
}

@test "enumerate --strict flags a dual-kind bug and exits 2" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    dual="$(new_bug "both kinds" kind:plan kind:bug)"
    run "$BREW_BASH" "$ENUM" --strict
    teardown_repo
    [ "$status" -eq 2 ]
    [[ "$output" == *"DELINEATION-VIOLATION=${dual}"* ]]
    [[ "$output" == *"both kind:plan and kind:bug"* ]]
}

@test "enumerate WITHOUT --strict is silent on a kindless bug and exits 0" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    kindless="$(new_bug "no discriminator")"
    run "$BREW_BASH" "$ENUM"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" != *"DELINEATION-VIOLATION"* ]]
    # The kindless bug is still enumerated (it just carries no kind filter).
    [[ "$output" == *"$kindless"* ]]
}

@test "enumerate --strict still exits 0 when every bug is well-delineated" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    new_bug "a plan" kind:plan >/dev/null
    new_bug "a bug" kind:bug >/dev/null
    run "$BREW_BASH" "$ENUM" --strict
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" != *"DELINEATION-VIOLATION"* ]]
}
