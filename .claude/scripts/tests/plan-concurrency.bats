#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Concurrency acceptance for the plan-tracking CRDT DAG
# (Plan 2026-07-28-plans-as-a-git-bug-backed-crdt-dag, Phase 6).
#
# This is the plan's HEADLINE test: it demonstrates the win that motivated the
# whole git-bug substrate (Decision D5). Two AI sessions attached to ONE worktree
# each advance a DIFFERENT ready phase of the same plan, and:
#
#   - both status flips land (no lost update),
#   - neither overwrites the other (per-phase phase/<slug>:<state> labels commute),
#   - no working-tree file is touched by either writer (state lives in refs/bugs/*,
#     out of the working tree — the reason same-worktree sessions don't contend).
#
# The two sessions fire concurrently, but they do NOT touch the git-bug store in
# parallel: each `plan-bug.sh` operation runs end-to-end under one exclusive flock
# (`with_store_lock`), so the store is accessed strictly one op at a time. That
# serialization is deliberate — git-bug 0.10.1's read path deadlocks under truly
# concurrent access (Risk-2, D5) — and it is exactly what these tests assert:
# concurrent SESSIONS are safe (both flips land intact, the working tree is
# untouched) because the store access is serialized, not because git-bug tolerates
# parallel access. A negative check confirms that two sessions flipping the SAME
# phase resolve to one valid lattice value with no corruption.
#
# The fixture mirrors plan-bug.bats: a hermetic git repo with a configured
# git-bug user and a `git` PATH shim making push/fetch local no-ops. The whole
# suite skips cleanly on a host without git-bug.

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    BUG="$ROOT/.claude/scripts/plan-bug.sh"
    PROJECT="$ROOT/.claude/scripts/plan-project.sh"
    SLUG="2026-07-28-a-concurrency-fixture"
}

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 || { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# A hermetic repo with a configured git-bug user and a `git` shim whose push/fetch
# are local no-ops. The shim forwards every other subcommand — including all
# `git bug` calls — to the real git.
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

labels_of() {
    git bug bug show "$1" --format json | jq -r '.labels[]?'
}

# A fixture plan-bug with two INDEPENDENT ready phases (neither depends on the
# other), so both are ready at once — the precondition for two writers to advance
# distinct phases in parallel.
make_two_ready_plan() {
    local id
    id="$("$BREW_BASH" "$BUG" new --slug "$SLUG" --title "Concurrency fixture" \
        --type tooling --release patch --body "overview")"
    "$BREW_BASH" "$BUG" phase-add --plan "$id" --node alpha --body "## Goal"$'\n'"Independent phase A."
    "$BREW_BASH" "$BUG" phase-add --plan "$id" --node beta --body "## Goal"$'\n'"Independent phase B."
    printf '%s' "$id"
}

# =========================================================================
# Precondition: the fixture really has two independent ready phases.
# =========================================================================

@test "fixture plan-bug exposes two independent ready phases" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(make_two_ready_plan)"
    ready="$("$BREW_BASH" "$PROJECT" ready "$id")"
    teardown_repo
    [[ "$ready" == *"READY alpha"* ]]
    [[ "$ready" == *"READY beta"* ]]
    [[ "$ready" == *"# 2 ready, 0 blocked"* ]]
}

# =========================================================================
# Headline: two concurrent writers on DIFFERENT ready phases.
# =========================================================================

@test "two writers flip different ready phases → both land, no lost update" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(make_two_ready_plan)"

    # Launch both writers concurrently; each flips a DIFFERENT phase to complete
    # through plan-bug.sh. Backgrounded against the same store, they contend for
    # the one store flock (with_store_lock) — which serializes them rather than
    # letting them deadlock the git-bug read path.
    "$BREW_BASH" "$BUG" phase-status --plan "$id" --node alpha --state complete &
    p1=$!
    "$BREW_BASH" "$BUG" phase-status --plan "$id" --node beta --state complete &
    p2=$!
    wait "$p1"
    rc1=$?
    wait "$p2"
    rc2=$?

    labels="$(labels_of "$id")"
    # Count the surviving status labels per phase — exactly one each, no dup.
    a_count="$(git bug bug show "$id" --format json |
        jq -r '[.labels[] | select(startswith("phase/alpha:"))] | length')"
    b_count="$(git bug bug show "$id" --format json |
        jq -r '[.labels[] | select(startswith("phase/beta:"))] | length')"
    teardown_repo

    # Both writers succeeded (the lock retry absorbed any contention).
    [ "$rc1" -eq 0 ]
    [ "$rc2" -eq 0 ]
    # Both flips landed — neither overwrote the other (labels commute per phase).
    [[ "$labels" == *"phase/alpha:complete"* ]]
    [[ "$labels" == *"phase/beta:complete"* ]]
    # Exactly one status label per phase (no lost update, no stale duplicate).
    [ "$a_count" -eq 1 ]
    [ "$b_count" -eq 1 ]
}

@test "concurrent writers touch no working-tree file (state lives in refs)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(make_two_ready_plan)"

    # Snapshot the working tree, run both concurrent flips, snapshot again. The
    # whole point of the refs-based store (D5): a status flip is a ref write, so
    # the working tree is byte-identical before and after — nothing to conflict on.
    before="$(git status --porcelain)"
    "$BREW_BASH" "$BUG" phase-status --plan "$id" --node alpha --state complete &
    "$BREW_BASH" "$BUG" phase-status --plan "$id" --node beta --state complete &
    wait
    after="$(git status --porcelain)"
    teardown_repo

    [ "$before" = "$after" ]
}

# =========================================================================
# Negative: two writers on the SAME phase resolve to a valid lattice value.
# =========================================================================

@test "same-phase contention resolves to a single valid state (no corruption)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(make_two_ready_plan)"

    # Two writers race the SAME phase to two different states. Each flip is a
    # remove-then-add label op run atomically under the store flock; whichever
    # acquires the lock last wins, but the result must always be exactly one
    # well-formed phase/alpha:<state> label drawn from the lattice — never zero,
    # never two, never a partial write.
    "$BREW_BASH" "$BUG" phase-status --plan "$id" --node alpha --state in-progress &
    "$BREW_BASH" "$BUG" phase-status --plan "$id" --node alpha --state complete &
    wait

    a_labels="$(git bug bug show "$id" --format json |
        jq -r '.labels[] | select(startswith("phase/alpha:"))')"
    a_count="$(printf '%s\n' "$a_labels" | grep -c . || true)"
    teardown_repo

    # Exactly one alpha status label survives (no corruption, no lost label).
    [ "$a_count" -eq 1 ]
    # And it is a valid lattice value.
    [[ "$a_labels" == "phase/alpha:in-progress" || "$a_labels" == "phase/alpha:complete" ]]
}
