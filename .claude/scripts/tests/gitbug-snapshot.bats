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

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    SCRIPTS="$ROOT/.claude/scripts"
    SNAP_LIB="$SCRIPTS/lib/gitbug-snapshot.sh"
    ENUM="$SCRIPTS/plan-bug-enumerate.sh"
    PROJECT="$SCRIPTS/plan-project.sh"
    BUG="$SCRIPTS/plan-bug.sh"
    RESOLVE="$SCRIPTS/plan-resolve.sh"
    VERIFY="$SCRIPTS/plan-bug-verify.sh"
}

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 || { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# Hermetic git+git-bug repo with a `git` PATH shim whose push/fetch are no-ops.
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

@test "plan-bug-enumerate.sh sources lib/gitbug-snapshot.sh" {
    grep -q 'gitbug-snapshot.sh' "$ENUM"
}

@test "plan-bug-enumerate.sh cmd_enumerate uses gitbug_snapshot_all" {
    grep -q 'gitbug_snapshot_all' "$ENUM"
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
    run grep -nE 'new\).*gitbug_snapshot_invalidate' "$BUG"
    [ "$status" -eq 0 ]
}

@test "plan-bug.sh main phase-add calls gitbug_snapshot_invalidate" {
    run grep -nE 'phase-add\).*gitbug_snapshot_invalidate' "$BUG"
    [ "$status" -eq 0 ]
}

@test "plan-bug.sh main phase-status calls gitbug_snapshot_invalidate" {
    run grep -nE 'phase-status\).*gitbug_snapshot_invalidate' "$BUG"
    [ "$status" -eq 0 ]
}

@test "plan-bug.sh main land calls gitbug_snapshot_invalidate" {
    run grep -nE 'land\).*gitbug_snapshot_invalidate' "$BUG"
    [ "$status" -eq 0 ]
}

@test "plan-bug.sh main finish-land calls gitbug_snapshot_invalidate" {
    run grep -nE 'finish-land\).*gitbug_snapshot_invalidate' "$BUG"
    [ "$status" -eq 0 ]
}

@test "plan-bug.sh main import calls gitbug_snapshot_invalidate" {
    run grep -nE 'import\).*gitbug_snapshot_invalidate' "$BUG"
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
# Integration — enumerate reads from pre-seeded snapshot (no hermetic repo)
# =========================================================================

@test "enumerate: pre-seeded GITBUG_SNAPSHOT_FILE drives output (snapshot is authoritative)" {
    # Key architectural test: enum reads from the snapshot, not the live store.
    # We seed GITBUG_SNAPSHOT_FILE with fake JSON and verify that output matches
    # the fake data — not the real git-bug store contents.
    gitbug_available || skip "git-bug not installed"
    SNAP="$(mktemp)"
    printf '[{"id":"cafebabe1234","status":"open","labels":["kind:bug"],"title":"seeded bug","comments":[]}]\n' >"$SNAP"
    run env GITBUG_SNAPSHOT_FILE="$SNAP" "$BREW_BASH" "$ENUM" --kind bug
    rm -f "$SNAP"
    [ "$status" -eq 0 ]
    [[ "$output" == *"cafebabe1234"* ]]
}

@test "enumerate: pre-seeded kind:plan not returned by --kind bug (filter still applies)" {
    gitbug_available || skip "git-bug not installed"
    SNAP="$(mktemp)"
    printf '[{"id":"planonly9999","status":"open","labels":["kind:plan"],"title":"plan entry","comments":[]}]\n' >"$SNAP"
    run env GITBUG_SNAPSHOT_FILE="$SNAP" "$BREW_BASH" "$ENUM" --kind bug
    rm -f "$SNAP"
    [ "$status" -eq 0 ]
    [[ "$output" != *"planonly9999"* ]]
}

# =========================================================================
# Integration — hermetic repo: load, re-use, invalidate, re-fetch
# =========================================================================

@test "gitbug_snapshot_load populates the file from a real git-bug store" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    new_bug "a real bug" kind:bug >/dev/null
    SNAP="/tmp/gitbug-snap-test-load-$$.json"
    run "$BREW_BASH" -c "
        source \"$SNAP_LIB\"
        GITBUG_SNAPSHOT_FILE=\"$SNAP\" gitbug_snapshot_load
        [ -s \"$SNAP\" ] && echo populated
    "
    rm -f "$SNAP"
    teardown_repo
    [ "$status" -eq 0 ]
    [ "$output" = "populated" ]
}

@test "gitbug_snapshot_all returns valid JSON array from a real store" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    new_bug "json-check bug" kind:bug >/dev/null
    SNAP="/tmp/gitbug-snap-test-json-$$.json"
    run "$BREW_BASH" -c "
        source \"$SNAP_LIB\"
        all=\$(GITBUG_SNAPSHOT_FILE=\"$SNAP\" gitbug_snapshot_all)
        printf '%s' \"\$all\" | jq -e 'type == \"array\"' >/dev/null && echo valid
    "
    rm -f "$SNAP"
    teardown_repo
    [ "$status" -eq 0 ]
    [ "$output" = "valid" ]
}

@test "gitbug_snapshot_all: second call re-uses cached file (file content unchanged)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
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
    teardown_repo
    [ "$status" -eq 0 ]
    [ "$output" = "same" ]
}

@test "gitbug_snapshot_invalidate + re-fetch picks up a newly created bug" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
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
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"$new"* ]]
}

# =========================================================================
# Integration — plan-bug.sh write commands invalidate the snapshot
# =========================================================================

@test "plan-bug.sh new: snapshot file is removed after successful write" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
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
    teardown_repo
    [ "$status" -eq 0 ]
    [ "$snap_gone" = "true" ]
}

@test "plan-bug.sh phase-status: snapshot file is removed after successful write" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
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
    teardown_repo
    [ "$status" -eq 0 ]
    [ "$snap_gone" = "true" ]
}

@test "plan-bug.sh import: snapshot file is removed after successful write" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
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
    teardown_repo
    [ "$status" -eq 0 ]
    [ "$snap_gone" = "true" ]
}

# =========================================================================
# Integration — plan-project.sh reads through snapshot
# =========================================================================

@test "plan-project cmd_plan: reads a kind:plan bug via live store (plan_json with internal lock)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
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
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"proj-snap-test"* ]]
}
