#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/plan-bug.sh — the WRITE path over git-bug for the
# plan-tracking CRDT DAG (Plan 2026-07-28-plans-as-a-git-bug-backed-crdt-dag,
# Phase 2).
#
# The headline test is the create → phase-add → phase-status → land ROUND TRIP
# against a hermetic git-bug repo: it asserts the resulting label set (kind:plan,
# slug:, type:, release:, phase/<slug>:<state>, landed:), the phase-node comment
# bodies (write-once node/deps headers), the annotated tag with its plan:<bug-id>
# trailer, and the closed status — i.e. every artifact Phase 2 produces.
#
# Every mutating git-bug op runs through with_gitbug_lock; the retry wrapper is
# exercised directly with a scripted-failure command shim. `land` delegates the
# tag to the reused tag-release.sh, so a `git` PATH shim makes `push`/`fetch`
# local (no network), exactly as tag-release.bats does.
#
# The whole suite skips cleanly on a host without git-bug.

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 || { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# setup_file runs ONCE for the whole file (bats-core), in a separate process from
# every setup()/@test/teardown() — so it builds the hermetic repo + git-bug identity
# + push/fetch-no-op git shim exactly once into $BATS_FILE_TMPDIR (a bats-managed
# path, not a plain shell variable, so it survives the process boundary) instead of
# every one of this file's ~10 round-trip tests separately paying git-init + a cold
# `git bug user new` (each independently ~300-500ms). Every test still creates its
# OWN bug via `new`/`git bug bug new` and asserts only against its own captured
# $id — never a global count or slug-based lookup — so sharing one store is safe
# (verified before this refactor: no test in this file enumerates the store).
#
# Must never fail the whole file on a host without git-bug: individual tests still
# gate on `gitbug_available || skip`, so a missing tool degrades to per-test skips,
# not a hard setup_file error (bats treats a fatal setup_file as failing every test).
setup_file() {
    gitbug_available || return 0
    REAL_GIT="$(command -v git)"
    (
        cd "$BATS_FILE_TMPDIR" || exit 1
        "$REAL_GIT" init -q
        "$REAL_GIT" config user.email t@t.local
        "$REAL_GIT" config user.name "Test Suite"
        "$REAL_GIT" config commit.gpgsign false
        "$REAL_GIT" commit -q --allow-empty -m init
        "$REAL_GIT" tag 0.3.8
        git bug user new --non-interactive --email t@t.local --name "Test Suite" >/dev/null 2>&1
    ) || true
    mkdir -p "$BATS_FILE_TMPDIR/bin"
    cat >"$BATS_FILE_TMPDIR/bin/git" <<SHIM
#!/usr/bin/env bash
# Forward to the real git except make 'push' and 'fetch' local no-ops so the
# land test never reaches a network — the local annotated tag is what we assert.
if [[ "\$1" == push || "\$1" == fetch ]]; then exit 0; fi
exec "$REAL_GIT" "\$@"
SHIM
    chmod +x "$BATS_FILE_TMPDIR/bin/git"
    return 0
}

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    SCRIPT="$ROOT/.claude/scripts/plan-bug.sh"
    LABELS="$ROOT/.claude/scripts/plan-labels.sh"
    SLUG="2026-07-28-a-fixture-plan"
}

# enter_fixture / leave_fixture — cd + PATH into the already-initialized file-level
# fixture (built once by setup_file). No init work happens here; that is the whole
# point of the collapse.
enter_fixture() {
    OLD_PWD="$PWD"
    OLD_PATH="$PATH"
    PATH="$BATS_FILE_TMPDIR/bin:$OLD_PATH"
    cd "$BATS_FILE_TMPDIR" || return 1
}

leave_fixture() {
    cd "$OLD_PWD" || return 1
    PATH="$OLD_PATH"
    unset OLD_PWD OLD_PATH
}

# labels_of <id> — newline-joined label set of a bug.
labels_of() {
    git bug bug show "$1" --format json | jq -r '.labels[]?'
}

# =========================================================================
# Argument / grammar guards (no git-bug needed)
# =========================================================================

@test "no subcommand → usage, exit 1" {
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 1 ]
}

@test "unknown subcommand → exit 1" {
    run "$BREW_BASH" "$SCRIPT" frobnicate
    [ "$status" -eq 1 ]
}

# Regression for bug abddea4b: the plan's "Unchanged behaviors" section listed
# cmd_close, cmd_phase_update, and cmd_comment as public subcommands — they are
# internal helpers and must NOT be accepted by the dispatch table.
@test "internal helper names are not valid public subcommands" {
    # Before the fix these would have exited 1 with "unknown subcommand" already,
    # but the bug was that plan documentation claimed otherwise; this test locks
    # the dispatch contract so a future refactor cannot accidentally expose them.
    run "$BREW_BASH" "$SCRIPT" cmd_close
    [ "$status" -eq 1 ]
    [[ "$output" == *"unknown subcommand"* ]]

    run "$BREW_BASH" "$SCRIPT" cmd_phase_update
    [ "$status" -eq 1 ]
    [[ "$output" == *"unknown subcommand"* ]]

    run "$BREW_BASH" "$SCRIPT" cmd_comment
    [ "$status" -eq 1 ]
    [[ "$output" == *"unknown subcommand"* ]]
}

@test "all documented public subcommands are present in the dispatch table" {
    # Verify that each public subcommand listed in the API comment block actually
    # appears in the dispatch (exits with usage/arg error, not "unknown subcommand").
    for sub in new phase-add phase-status land finish-land import; do
        run "$BREW_BASH" "$SCRIPT" "$sub"
        # A missing subcommand would say "unknown subcommand"; a present one that
        # receives no args exits 1 with an argument error — both exit 1, so
        # distinguish by the absence of "unknown subcommand" in the output.
        [[ "$output" != *"unknown subcommand"* ]] || {
            echo "subcommand '$sub' missing from dispatch table" >&2
            return 1
        }
    done
}

@test "new requires --slug/--title/--release" {
    run "$BREW_BASH" "$SCRIPT" new --title t --release patch
    [ "$status" -eq 1 ]
    run "$BREW_BASH" "$SCRIPT" new --slug "$SLUG" --release patch
    [ "$status" -eq 1 ]
    run "$BREW_BASH" "$SCRIPT" new --slug "$SLUG" --title t
    [ "$status" -eq 1 ]
}

@test "new rejects a non-date slug before any write" {
    run "$BREW_BASH" "$SCRIPT" new --slug not-a-date --title t --release patch --body x
    [ "$status" -eq 1 ]
}

@test "new rejects a bad --type" {
    run "$BREW_BASH" "$SCRIPT" new --slug "$SLUG" --title t --release patch --type widget --body x
    [ "$status" -eq 1 ]
}

@test "phase-add requires --plan and --node" {
    run "$BREW_BASH" "$SCRIPT" phase-add --node x --body y
    [ "$status" -eq 1 ]
    run "$BREW_BASH" "$SCRIPT" phase-add --plan deadbeef --body y
    [ "$status" -eq 1 ]
}

@test "phase-status requires --plan/--node/--state" {
    run "$BREW_BASH" "$SCRIPT" phase-status --node x --state complete
    [ "$status" -eq 1 ]
    run "$BREW_BASH" "$SCRIPT" phase-status --plan p --node x
    [ "$status" -eq 1 ]
}

# =========================================================================
# with_gitbug_lock retry wrapper — exercised directly with a scripted command.
# =========================================================================

@test "with_gitbug_lock retries a lock failure then succeeds" {
    # Source the REAL script (guarded main → functions callable) and drive the
    # actual with_gitbug_lock: a command that emits a 'lock' error twice, then
    # succeeds, must return 0 after retrying — not a reimplementation of it.
    STATE="$(mktemp)"
    printf '0' >"$STATE"
    run env GITBUG_LOCK_SLEEP=0 STATE="$STATE" "$BREW_BASH" -c '
        source "'"$SCRIPT"'"
        flaky() {
            local n; n="$(cat "$STATE")"
            if ((n < 2)); then echo $((n + 1)) >"$STATE"; echo "cannot lock the index" >&2; return 1; fi
            return 0
        }
        with_gitbug_lock flaky
    '
    rm -f "$STATE"
    [ "$status" -eq 0 ]
}

@test "with_gitbug_lock does NOT retry a non-lock failure" {
    run env GITBUG_LOCK_SLEEP=0 "$BREW_BASH" -c '
        source "'"$SCRIPT"'"
        boom() { echo "bad bug id" >&2; return 3; }
        with_gitbug_lock boom
    '
    [ "$status" -eq 3 ]
    [[ "$output" == *"bad bug id"* ]]
}

# =========================================================================
# Round trip: new → phase-add → phase-status → land
# =========================================================================

@test "new creates a plan-bug with kind/slug/type/release labels" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    id="$("$BREW_BASH" "$SCRIPT" new --slug "$SLUG" --title "A fixture plan" \
        --type tooling --release patch --body "overview body")"
    labels="$(labels_of "$id")"
    leave_fixture
    [ -n "$id" ]
    [[ "$labels" == *"kind:plan"* ]]
    [[ "$labels" == *"slug:$SLUG"* ]]
    [[ "$labels" == *"type:tooling"* ]]
    [[ "$labels" == *"release:patch"* ]]
}

@test "new defaults --type to swift-macro" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    id="$("$BREW_BASH" "$SCRIPT" new --slug "$SLUG" --title t --release minor --body b)"
    labels="$(labels_of "$id")"
    leave_fixture
    [[ "$labels" == *"type:swift-macro"* ]]
}

@test "phase-add writes a node comment and a not-started status label" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    id="$("$BREW_BASH" "$SCRIPT" new --slug "$SLUG" --title t --release patch --body b)"
    "$BREW_BASH" "$SCRIPT" phase-add --plan "$id" --node label-grammar --body "## Goal"$'\n'"Lock the grammar."
    "$BREW_BASH" "$SCRIPT" phase-add --plan "$id" --node plan-crud --deps label-grammar \
        --body "## Goal"$'\n'"CRUD scripts."
    labels="$(labels_of "$id")"
    # Pull the second comment's header back and parse it.
    body="$(git bug bug show "$id" --format json | jq -r '.comments[] | .message' | grep -F 'node: plan-crud')"
    node="$("$BREW_BASH" "$LABELS" parse-header --node "$body")"
    deps="$("$BREW_BASH" "$LABELS" parse-header --deps "$body")"
    leave_fixture
    [[ "$labels" == *"phase/label-grammar:not-started"* ]]
    [[ "$labels" == *"phase/plan-crud:not-started"* ]]
    [ "$node" = "plan-crud" ]
    [ "$deps" = "label-grammar" ]
}

@test "phase-add preserves markdown headings in the body (not stripped by -F, regression)" {
    # git bug bug comment new -F <file> silently strips any line starting
    # with '#' (git's comment-char convention) — a distinct, severe defect
    # from bug 7b49bcc discovered while repairing it. phase-add must pass the
    # body via -m, not -F, or a '### Checklist' sub-heading (used in 46+ real
    # plan files) is silently destroyed.
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    id="$("$BREW_BASH" "$SCRIPT" new --slug "$SLUG" --title t --release patch --body b)"
    "$BREW_BASH" "$SCRIPT" phase-add --plan "$id" --node projector \
        --body "## Goal"$'\n\n'"### Checklist"$'\n\n'"- [ ] a task"
    body="$(git bug bug show "$id" --format json | jq -r '.comments[] | .message' | grep -A5 'node: projector')"
    leave_fixture
    [[ "$body" == *"## Goal"* ]]
    [[ "$body" == *"### Checklist"* ]]
}

@test "phase-add is idempotent per (plan,node)" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    id="$("$BREW_BASH" "$SCRIPT" new --slug "$SLUG" --title t --release patch --body b)"
    "$BREW_BASH" "$SCRIPT" phase-add --plan "$id" --node projector --body "first"
    "$BREW_BASH" "$SCRIPT" phase-add --plan "$id" --node projector --body "second"
    count="$(git bug bug show "$id" --format json |
        jq -r '[.comments[] | .message | select(contains("node: projector"))] | length')"
    leave_fixture
    [ "$count" -eq 1 ]
}

@test "phase-status flips the label, keeping exactly one phase/<node>:* label" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    id="$("$BREW_BASH" "$SCRIPT" new --slug "$SLUG" --title t --release patch --body b)"
    "$BREW_BASH" "$SCRIPT" phase-add --plan "$id" --node projector --body "body"
    "$BREW_BASH" "$SCRIPT" phase-status --plan "$id" --node projector --state in-progress
    "$BREW_BASH" "$SCRIPT" phase-status --plan "$id" --node projector --state complete
    mapcount="$(git bug bug show "$id" --format json |
        jq -r '[.labels[] | select(startswith("phase/projector:"))] | length')"
    labels="$(labels_of "$id")"
    leave_fixture
    [ "$mapcount" -eq 1 ]
    [[ "$labels" == *"phase/projector:complete"* ]]
    [[ "$labels" != *"phase/projector:in-progress"* ]]
    [[ "$labels" != *"phase/projector:not-started"* ]]
}

@test "phase-status setting the current state is a no-op (idempotent)" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    id="$("$BREW_BASH" "$SCRIPT" new --slug "$SLUG" --title t --release patch --body b)"
    "$BREW_BASH" "$SCRIPT" phase-add --plan "$id" --node projector --body "body"
    run "$BREW_BASH" "$SCRIPT" phase-status --plan "$id" --node projector --state not-started
    st="$status"
    labels="$(labels_of "$id")"
    leave_fixture
    [ "$st" -eq 0 ]
    [[ "$labels" == *"phase/projector:not-started"* ]]
}

@test "land computes the version, tags with a plan:<id> trailer, stamps landed:, closes the bug" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    id="$("$BREW_BASH" "$SCRIPT" new --slug "$SLUG" --title t --release patch --body b)"
    "$BREW_BASH" "$SCRIPT" phase-add --plan "$id" --node only-phase --body "body"
    "$BREW_BASH" "$SCRIPT" phase-status --plan "$id" --node only-phase --state complete
    out="$("$BREW_BASH" "$SCRIPT" land --plan "$id" --max-retries 1)"
    labels="$(labels_of "$id")"
    tagmsg="$(git for-each-ref --format='%(contents)' "refs/tags/0.3.9")"
    st="$(git bug bug show "$id" --field status)"
    leave_fixture
    [ "$out" = "LANDED=0.3.9" ]
    [[ "$labels" == *"landed:0.3.9"* ]]
    [[ "$tagmsg" == *"plan: $id"* ]]
    [ "$st" = "closed" ]
}

@test "land fails when the plan-bug has no release: label" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    # A bare bug with only kind:plan — no release: label.
    id="$(git bug bug new --non-interactive -t t -m b | head -n1 | awk '{print $1}')"
    git bug bug label new "$id" "kind:plan" >/dev/null
    run "$BREW_BASH" "$SCRIPT" land --plan "$id" --max-retries 1
    leave_fixture
    [ "$status" -eq 1 ]
}

# finish-land — post-tag stamp+close (bug 60ad96f); no tag push
@test "finish-land stamps landed: and closes an open plan-bug" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    id="$("$BREW_BASH" "$SCRIPT" new --slug "$SLUG" --title t --release patch --body b)"
    out="$("$BREW_BASH" "$SCRIPT" finish-land --plan "$id" --version 0.3.20)"
    labels="$(labels_of "$id")"
    st="$(git bug bug show "$id" --field status)"
    leave_fixture
    [[ "$out" == *"PLAN_BUG_CLOSED=$id"* ]]
    [[ "$out" == *"LANDED=0.3.20"* ]]
    [[ "$labels" == *"landed:0.3.20"* ]]
    [ "$st" = "closed" ]
}

@test "finish-land is idempotent when already landed and closed" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    id="$("$BREW_BASH" "$SCRIPT" new --slug "$SLUG" --title t --release patch --body b)"
    "$BREW_BASH" "$SCRIPT" finish-land --plan "$id" --version 0.3.20 >/dev/null
    out="$("$BREW_BASH" "$SCRIPT" finish-land --plan "$id" --version 0.3.20)"
    st="$(git bug bug show "$id" --field status)"
    leave_fixture
    [[ "$out" == *"PLAN_BUG_CLOSED=$id"* ]]
    [[ "$out" == *"LANDED=0.3.20"* ]]
    [ "$st" = "closed" ]
}

@test "finish-land rejects a non-X.Y.Z version" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    id="$("$BREW_BASH" "$SCRIPT" new --slug "$SLUG" --title t --release patch --body b)"
    run "$BREW_BASH" "$SCRIPT" finish-land --plan "$id" --version not-a-version
    leave_fixture
    [ "$status" -eq 1 ]
}
