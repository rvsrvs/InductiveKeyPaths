#!/usr/bin/env bats
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/lib/gitbug-snapshot.sh and the snapshot integration
# in plan-bug-enumerate.sh, plan-project.sh, plan-bug.sh, and plan-resolve.sh.
#
# The snapshot pattern: `git bug bug --format json` (all bugs, ~90ms) is called
# ONCE per session and cached in /tmp. All read-path scripts use the cache; every
# plan-bug.sh write calls gitbug_snapshot_invalidate so the next reader re-fetches.
# This replaced the former per-ref loop of 166 × git bug bug show (~27s total).
#
# Coverage:
#   static    — source paths, pattern assertions (no git-bug required)
#   unit      — gitbug_snapshot_file, _load, _all, _invalidate in isolation
#   integ     — end-to-end with a hermetic git-bug store (skips if git-bug absent)

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 || { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# case_arm_calls_invalidate <file> <case-label> — true if the `case` arm whose
# pattern is exactly "<case-label>)" (anchored at line start, so "land)" does not
# also match a "finish-land)" arm) calls gitbug_snapshot_invalidate before the
# arm's closing ";;". The call lives on its own line after the case pattern, so a
# single-line `grep -E 'X\).*gitbug_snapshot_invalidate'` never matches it.
case_arm_calls_invalidate() {
    local file="$1" label="$2"
    awk -v pat="^[[:space:]]*${label}\\)" '
        $0 ~ pat { in_arm = 1 }
        in_arm && /gitbug_snapshot_invalidate/ { found = 1 }
        in_arm && /;;/ { exit }
        END { exit !found }
    ' "$file"
}

# setup_file runs ONCE for the whole file (bats-core), in a separate process from
# every setup()/@test/teardown() — builds the hermetic repo + git-bug identity +
# push/fetch-no-op git shim exactly once into $BATS_FILE_TMPDIR (a bats-managed
# path, so it survives the process boundary) instead of every one of this file's
# 8 repo-needing tests separately paying git-init + a cold `git bug user new`.
# Every test creates its OWN uniquely-named/uniquely-IDed bug and asserts only
# against that — no test enumerates a total count or assumes an empty store — so
# sharing one store is safe (verified before this refactor).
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
        git bug user new --non-interactive --email t@t.local --name "Test Suite" >/dev/null 2>&1
    ) || true
    mkdir -p "$BATS_FILE_TMPDIR/bin"
    cat >"$BATS_FILE_TMPDIR/bin/git" <<SHIM
#!/usr/bin/env bash
if [[ "\$1" == push || "\$1" == fetch ]]; then exit 0; fi
exec "$REAL_GIT" "\$@"
SHIM
    chmod +x "$BATS_FILE_TMPDIR/bin/git"
    return 0
}

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    SCRIPTS="$ROOT/.claude/scripts"
    SNAP_LIB="$SCRIPTS/lib/gitbug-snapshot.sh"
    ENUM="$SCRIPTS/plan-bug-enumerate.sh"
    PROJECT="$SCRIPTS/plan-project.sh"
    BUG="$SCRIPTS/plan-bug.sh"
    RESOLVE="$SCRIPTS/plan-resolve.sh"
    VERIFY="$SCRIPTS/plan-bug-verify.sh"
    export PROJECT_ROOT="${BATS_FILE_TMPDIR:-${BATS_TEST_TMPDIR:-$PWD}}"
}

# enter_fixture / leave_fixture — cd + PATH into the already-initialized file-level
# fixture (built once by setup_file). No init work happens here.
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

new_bug() {
    local title="$1"; shift
    local id
    id="$(git bug bug new --non-interactive -t "$title" -m body | head -n1 | awk '{print $1}')"
    [[ -n "$id" ]] || return 1
    [[ $# -gt 0 ]] && git bug bug label new "$id" "$@" >/dev/null
    printf '%s' "$id"
}

# =========================================================================
# Static analysis — source paths and pattern assertions (no git-bug)
# =========================================================================

@test "lib/gitbug-snapshot.sh exists" {
    [ -f "$SNAP_LIB" ]
}

@test "gitbug-snapshot.sh has idempotent source guard" {
    grep -q 'GITBUG_SNAPSHOT_LIB_SOURCED' "$SNAP_LIB"
}

@test "gitbug-snapshot.sh sources gitbug-store-lock.sh for with_store_lock" {
    grep -q 'gitbug-store-lock.sh' "$SNAP_LIB"
}

@test "plan-bug-enumerate.sh does not depend on lib/gitbug-snapshot.sh (bug aaf8251)" {
    # plan-bug-enumerate.sh's fast path reads git objects directly (git
    # for-each-ref + cat-file, no git-bug process per entry) — a ~10x-faster
    # rewrite (bug aaf8251) that supersedes the snapshot cache entirely for
    # this script, rather than sourcing it. See the script's own header.
    run grep -q 'gitbug-snapshot.sh' "$ENUM"
    [ "$status" -eq 1 ]
}

@test "plan-bug-enumerate.sh reads git objects directly, not via git-bug subprocess" {
    grep -q 'for-each-ref' "$ENUM"
    grep -q 'cat-file' "$ENUM"
}

@test "plan-project.sh sources lib/gitbug-snapshot.sh" {
    grep -q 'gitbug-snapshot.sh' "$PROJECT"
}

@test "plan-project.sh all_plan_ids uses gitbug_snapshot_all; plan_json has no outer with_store_lock" {
    # all_plan_ids (used by cmd_index) uses the bulk snapshot — no comments needed.
    grep -q 'gitbug_snapshot_all' "$PROJECT"
    # plan_json uses with_store_lock git bug bug show (single-bug, needs comment bodies);
    # it is NOT called via an outer with_store_lock wrapper — it acquires its own lock.
    run grep -nE 'with_store_lock plan_json' "$PROJECT"
    [ "$status" -eq 1 ]
}

@test "plan-project.sh cmd_plan reads via plan_json without with_store_lock wrapper" {
    run grep -nE 'plan\) with_store_lock cmd_plan' "$PROJECT"
    [ "$status" -eq 1 ]
}

@test "plan-project.sh cmd_ready reads via plan_json without with_store_lock wrapper" {
    run grep -nE 'ready\) with_store_lock cmd_ready' "$PROJECT"
    [ "$status" -eq 1 ]
}

@test "plan-resolve.sh sources lib/gitbug-snapshot.sh" {
    grep -q 'gitbug-snapshot.sh' "$RESOLVE"
}

@test "plan-resolve.sh _read_plan_bug uses gitbug_snapshot_all" {
    grep -q 'gitbug_snapshot_all' "$RESOLVE"
}

@test "plan-resolve.sh _read_plan_bug does not call with_store_lock for each bug read" {
    run grep -nE 'with_store_lock.*_read_plan_bug' "$RESOLVE"
    [ "$status" -eq 1 ]
}

@test "plan-bug.sh sources lib/gitbug-snapshot.sh" {
    grep -q 'gitbug-snapshot.sh' "$BUG"
}

@test "plan-bug.sh main new calls gitbug_snapshot_invalidate" {
    run case_arm_calls_invalidate "$BUG" new
    [ "$status" -eq 0 ]
}

@test "plan-bug.sh main phase-add calls gitbug_snapshot_invalidate" {
    run case_arm_calls_invalidate "$BUG" phase-add
    [ "$status" -eq 0 ]
}

@test "plan-bug.sh main phase-status calls gitbug_snapshot_invalidate" {
    run case_arm_calls_invalidate "$BUG" phase-status
    [ "$status" -eq 0 ]
}

@test "plan-bug.sh main land calls gitbug_snapshot_invalidate" {
    run case_arm_calls_invalidate "$BUG" land
    [ "$status" -eq 0 ]
}

@test "plan-bug.sh main finish-land calls gitbug_snapshot_invalidate" {
    run case_arm_calls_invalidate "$BUG" finish-land
    [ "$status" -eq 0 ]
}

@test "plan-bug.sh main import calls gitbug_snapshot_invalidate" {
    run case_arm_calls_invalidate "$BUG" import
    [ "$status" -eq 0 ]
}

@test "plan-bug-verify.sh sources lib/gitbug-snapshot.sh" {
    grep -q 'gitbug-snapshot.sh' "$VERIFY"
}

# =========================================================================
# Unit — snapshot file operations (bash only, no git-bug)
# =========================================================================

@test "GITBUG_SNAPSHOT_FILE: gitbug_snapshot_file returns the pinned path" {
    SNAP="$(mktemp)"
    run "$BREW_BASH" -c "
        source \"$SNAP_LIB\"
        GITBUG_SNAPSHOT_FILE=\"$SNAP\"
        gitbug_snapshot_file
    "
    rm -f "$SNAP"
    [ "$status" -eq 0 ]
    [ "$output" = "$SNAP" ]
}

@test "gitbug_snapshot_invalidate removes an existing snapshot file" {
    SNAP="$(mktemp)"
    printf 'dummy\n' >"$SNAP"
    "$BREW_BASH" -c "
        source \"$SNAP_LIB\"
        GITBUG_SNAPSHOT_FILE=\"$SNAP\" gitbug_snapshot_invalidate
    "
    [ ! -f "$SNAP" ]
}

@test "gitbug_snapshot_invalidate is idempotent when file is absent" {
    SNAP="/tmp/gitbug-snap-test-absent-$$.json"
    run "$BREW_BASH" -c "
        source \"$SNAP_LIB\"
        GITBUG_SNAPSHOT_FILE=\"$SNAP\" gitbug_snapshot_invalidate
        GITBUG_SNAPSHOT_FILE=\"$SNAP\" gitbug_snapshot_invalidate
        echo ok
    "
    [ "$status" -eq 0 ]
    [ "$output" = "ok" ]
}

@test "gitbug_snapshot_load returns 0 when snapshot file is pre-seeded" {
    SNAP="$(mktemp)"
    printf '[]\n' >"$SNAP"
    run "$BREW_BASH" -c "
        source \"$SNAP_LIB\"
        GITBUG_SNAPSHOT_FILE=\"$SNAP\" gitbug_snapshot_load
    "
    rm -f "$SNAP"
    [ "$status" -eq 0 ]
}

@test "gitbug_snapshot_all returns pre-seeded JSON content verbatim" {
    SNAP="$(mktemp)"
    printf '[{"id":"aabbcc001122","status":"open","labels":["kind:bug"],"title":"fixture"}]\n' >"$SNAP"
    run "$BREW_BASH" -c "
        source \"$SNAP_LIB\"
        GITBUG_SNAPSHOT_FILE=\"$SNAP\" gitbug_snapshot_all
    "
    rm -f "$SNAP"
    [ "$status" -eq 0 ]
    [[ "$output" == *"aabbcc001122"* ]]
}

@test "gitbug_snapshot_load skips fetch when file is pre-seeded (no lock acquired)" {
    # Verify the pre-seeded-file fast-path: with a non-empty GITBUG_SNAPSHOT_FILE,
    # gitbug_snapshot_all returns the file content without touching with_store_lock.
    # We prove this by checking the returned content matches the seeded fake data,
    # not any real git-bug output.
    SNAP="$(mktemp)"
    UNIQUE_ID="deadbeef00000$(date +%s)"
    printf '[{"id":"%s","status":"open","labels":["kind:plan"],"title":"skip-test"}]\n' "$UNIQUE_ID" >"$SNAP"
    run "$BREW_BASH" -c "
        source \"$SNAP_LIB\"
        GITBUG_SNAPSHOT_FILE=\"$SNAP\" gitbug_snapshot_all
    "
    rm -f "$SNAP"
    [ "$status" -eq 0 ]
    [[ "$output" == *"$UNIQUE_ID"* ]]
}

@test "source guard: sourcing lib twice does not redefine functions" {
    run "$BREW_BASH" -c "
        source \"$SNAP_LIB\"
        before=\$(type -t gitbug_snapshot_all)
        source \"$SNAP_LIB\"
        after=\$(type -t gitbug_snapshot_all)
        [ \"\$before\" = \"\$after\" ] && echo ok
    "
    [ "$status" -eq 0 ]
    [ "$output" = "ok" ]
}

# =========================================================================
# Integration — enumerate ignores GITBUG_SNAPSHOT_FILE (direct-read, bug aaf8251)
# =========================================================================

@test "enumerate: a pre-seeded GITBUG_SNAPSHOT_FILE is ignored — output reflects the live store" {
    # Key architectural test (corrected for bug aaf8251's direct-read rewrite):
    # plan-bug-enumerate.sh does not consult GITBUG_SNAPSHOT_FILE at all — it
    # reads refs/bugs/* directly. Seed a snapshot with fabricated data that
    # does NOT exist in the store, then verify a REAL bug (created after the
    # fake snapshot was written) is what actually appears.
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    real="$(new_bug "real bug" kind:bug)"
    SNAP="$(mktemp)"
    printf '[{"id":"cafebabe1234","status":"open","labels":["kind:bug"],"title":"seeded bug","comments":[]}]\n' >"$SNAP"
    run env GITBUG_SNAPSHOT_FILE="$SNAP" "$BREW_BASH" "$ENUM" --kind bug
    rm -f "$SNAP"
    leave_fixture
    [ "$status" -eq 0 ]
    [[ "$output" == *"$real"* ]]
    [[ "$output" != *"cafebabe1234"* ]]
}

@test "enumerate: --kind bug filter applies to the live store regardless of a stale GITBUG_SNAPSHOT_FILE" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    plan="$(new_bug "a plan" kind:plan)"
    bug="$(new_bug "a bug" kind:bug)"
    SNAP="$(mktemp)"
    printf '[{"id":"planonly9999","status":"open","labels":["kind:plan"],"title":"plan entry","comments":[]}]\n' >"$SNAP"
    run env GITBUG_SNAPSHOT_FILE="$SNAP" "$BREW_BASH" "$ENUM" --kind bug
    rm -f "$SNAP"
    leave_fixture
    [ "$status" -eq 0 ]
    [[ "$output" == *"$bug"* ]]
    [[ "$output" != *"$plan"* ]]
    [[ "$output" != *"planonly9999"* ]]
}

# =========================================================================
# Integration — hermetic repo: load, re-use, invalidate, re-fetch
# =========================================================================

@test "gitbug_snapshot_load populates the file from a real git-bug store" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    new_bug "a real bug" kind:bug >/dev/null
    SNAP="/tmp/gitbug-snap-test-load-$$.json"
    run "$BREW_BASH" -c "
        source \"$SNAP_LIB\"
        GITBUG_SNAPSHOT_FILE=\"$SNAP\" gitbug_snapshot_load
        [ -s \"$SNAP\" ] && echo populated
    "
    rm -f "$SNAP"
    leave_fixture
    [ "$status" -eq 0 ]
    [ "$output" = "populated" ]
}

@test "gitbug_snapshot_all returns valid JSON array from a real store" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    new_bug "json-check bug" kind:bug >/dev/null
    SNAP="/tmp/gitbug-snap-test-json-$$.json"
    run "$BREW_BASH" -c "
        source \"$SNAP_LIB\"
        all=\$(GITBUG_SNAPSHOT_FILE=\"$SNAP\" gitbug_snapshot_all)
        printf '%s' \"\$all\" | jq -e 'type == \"array\"' >/dev/null && echo valid
    "
    rm -f "$SNAP"
    leave_fixture
    [ "$status" -eq 0 ]
    [ "$output" = "valid" ]
}

@test "gitbug_snapshot_all: second call re-uses cached file (file content unchanged)" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    bid="$(new_bug "cache-test" kind:bug)"
    SNAP="/tmp/gitbug-snap-test-reuse-$$.json"
    run "$BREW_BASH" -c "
        source \"$SNAP_LIB\"
        GITBUG_SNAPSHOT_FILE=\"$SNAP\" gitbug_snapshot_all >/dev/null
        first_mtime=\$(stat -f '%m' \"$SNAP\" 2>/dev/null || stat -c '%Y' \"$SNAP\")
        sleep 1
        GITBUG_SNAPSHOT_FILE=\"$SNAP\" gitbug_snapshot_all >/dev/null
        second_mtime=\$(stat -f '%m' \"$SNAP\" 2>/dev/null || stat -c '%Y' \"$SNAP\")
        [ \"\$first_mtime\" = \"\$second_mtime\" ] && echo same
    "
    rm -f "$SNAP"
    leave_fixture
    [ "$status" -eq 0 ]
    [ "$output" = "same" ]
}

@test "gitbug_snapshot_invalidate + re-fetch picks up a newly created bug" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    old="$(new_bug "old bug" kind:bug)"
    SNAP="/tmp/gitbug-snap-test-refetch-$$.json"
    # First load: only old bug present.
    GITBUG_SNAPSHOT_FILE="$SNAP" "$BREW_BASH" -c "
        source \"$SNAP_LIB\"
        GITBUG_SNAPSHOT_FILE=\"$SNAP\" gitbug_snapshot_load >/dev/null
    " 2>/dev/null || true
    # Add a new bug AFTER the snapshot was taken.
    new="$(new_bug "new bug" kind:bug)"
    # Without invalidation, snapshot still has only old bug.
    run "$BREW_BASH" -c "
        source \"$SNAP_LIB\"
        GITBUG_SNAPSHOT_FILE=\"$SNAP\" gitbug_snapshot_all
    "
    [[ "$output" != *"$new"* ]]
    # Now invalidate and re-fetch.
    "$BREW_BASH" -c "source \"$SNAP_LIB\"; GITBUG_SNAPSHOT_FILE=\"$SNAP\" gitbug_snapshot_invalidate"
    run "$BREW_BASH" -c "
        source \"$SNAP_LIB\"
        GITBUG_SNAPSHOT_FILE=\"$SNAP\" gitbug_snapshot_all
    "
    rm -f "$SNAP"
    leave_fixture
    [ "$status" -eq 0 ]
    [[ "$output" == *"$new"* ]]
}

# =========================================================================
# Integration — plan-bug.sh write commands invalidate the snapshot
# =========================================================================

@test "plan-bug.sh new: snapshot file is removed after successful write" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    SNAP="$(mktemp)"
    printf '[]\n' >"$SNAP"   # pre-seeded (non-empty, so load skips fetch)
    run env GITBUG_SNAPSHOT_FILE="$SNAP" \
        "$BREW_BASH" "$BUG" new \
            --slug 2026-08-07-snap-invalidate-test \
            --title "Snapshot invalidation fixture" \
            --release patch \
            --body "test body"
    snap_gone=false
    [ ! -f "$SNAP" ] && snap_gone=true
    rm -f "$SNAP"
    leave_fixture
    [ "$status" -eq 0 ]
    [ "$snap_gone" = "true" ]
}

@test "plan-bug.sh phase-status: snapshot file is removed after successful write" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    id="$(new_bug "phase-status fixture" kind:plan)"
    LABELS="$SCRIPTS/plan-labels.sh"
    status_label="$("$BREW_BASH" "$LABELS" emit phase phase-0 not-started)"
    git bug bug label new "$id" "$status_label" >/dev/null
    SNAP="$(mktemp)"
    printf '[]\n' >"$SNAP"
    run env GITBUG_SNAPSHOT_FILE="$SNAP" \
        "$BREW_BASH" "$BUG" phase-status --plan "$id" --node phase-0 --state in-progress
    snap_gone=false
    [ ! -f "$SNAP" ] && snap_gone=true
    rm -f "$SNAP"
    leave_fixture
    [ "$status" -eq 0 ]
    [ "$snap_gone" = "true" ]
}

@test "plan-bug.sh import: snapshot file is removed after successful write" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    PF="$(mktemp)"
    printf 'phase-0 complete\n' >"$PF"
    SNAP="$(mktemp)"
    printf '[]\n' >"$SNAP"
    run env GITBUG_SNAPSHOT_FILE="$SNAP" \
        "$BREW_BASH" "$BUG" import \
            --slug 2026-08-07-snap-import-test \
            --release patch \
            --type swift-macro \
            --phases-file "$PF"
    snap_gone=false
    [ ! -f "$SNAP" ] && snap_gone=true
    rm -f "$SNAP" "$PF"
    leave_fixture
    [ "$status" -eq 0 ]
    [ "$snap_gone" = "true" ]
}

# =========================================================================
# Integration — plan-project.sh reads through snapshot
# =========================================================================

@test "plan-project cmd_plan: reads a kind:plan bug via live store (plan_json with internal lock)" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    mkdir -p plans    # plan subcommand writes the rendered file here
    PLANBUG="$SCRIPTS/plan-bug.sh"
    id="$("$BREW_BASH" "$PLANBUG" new \
        --slug 2026-08-07-proj-snap-test \
        --title "Project snapshot test" \
        --release patch \
        --body "body")"
    SNAP="/tmp/gitbug-snap-test-proj-$$.json"
    run env GITBUG_SNAPSHOT_FILE="$SNAP" "$BREW_BASH" "$PROJECT" plan "$id"
    rm -f "$SNAP"
    leave_fixture
    [ "$status" -eq 0 ]
    [[ "$output" == *"proj-snap-test"* ]]
}
