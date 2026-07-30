#!/usr/bin/env bats
# Tests for the shared git-bug store lock helper
# (Plan 2026-07-29-plan-dag-hardening-self-triage, Phase 1, Decision D1).
#
# Phase 1 extracts with_store_lock / with_gitbug_lock into ONE sourceable helper
# (.claude/scripts/lib/gitbug-store-lock.sh) and routes EVERY git-bug access — the
# write path (plan-bug.sh) AND the read scripts (plan-project.sh, plan-resolve.sh,
# plan-import.sh) — through it. This suite pins two things:
#
#   1. STRUCTURE — there is exactly one definition of each lock function (in the
#      helper), and no plan-tracking script carries a second inline `flock` on the
#      store. This is the "single definition / all route through it" invariant.
#   2. BEHAVIOUR — a concurrent projector READ and a status-flip WRITE against one
#      store both complete (no deadlock) and the write lands intact. This is the
#      0.3.9 D5 read-path-deadlock the shared lock closes: before Phase 1 the read
#      scripts were unlocked, so a read could block forever against a write.
#
# The behaviour test skips cleanly on a host without git-bug; the structure tests
# are pure static checks and always run.

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    SCRIPTS="$ROOT/.claude/scripts"
    HELPER="$SCRIPTS/lib/gitbug-store-lock.sh"
    BUG="$SCRIPTS/plan-bug.sh"
    PROJECT="$SCRIPTS/plan-project.sh"
    SLUG="2026-07-28-a-lock-fixture"
}

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 || { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# A hermetic repo with a configured git-bug user and a `git` shim whose push/fetch
# are local no-ops (mirrors plan-concurrency.bats). Forwards every other
# subcommand — including all `git bug` calls — to the real git.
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

# =========================================================================
# STRUCTURE: one shared definition; every script routes through it.
# =========================================================================

@test "the shared helper exists and is the single with_store_lock definition" {
    [ -f "$HELPER" ]
    # Exactly one `with_store_lock() {` definition across all plan-tracking scripts,
    # and it lives in the helper — no script carries a second inline copy.
    defs="$(grep -rl '^with_store_lock() {' \
        "$HELPER" "$SCRIPTS/plan-bug.sh" "$SCRIPTS/plan-project.sh" \
        "$SCRIPTS/plan-resolve.sh" "$SCRIPTS/plan-import.sh")"
    [ "$defs" = "$HELPER" ]
}

@test "with_gitbug_lock is defined only in the shared helper" {
    defs="$(grep -rl '^with_gitbug_lock() {' \
        "$HELPER" "$SCRIPTS/plan-bug.sh" "$SCRIPTS/plan-project.sh" \
        "$SCRIPTS/plan-resolve.sh" "$SCRIPTS/plan-import.sh")"
    [ "$defs" = "$HELPER" ]
}

@test "no plan-tracking script carries a second inline flock on the store" {
    # Only the helper may CALL flock; a stray `flock` command in any other
    # plan-tracking script would be a second, un-shared lock path (the thing
    # Phase 1 removes). Match a flock invocation (optionally indented, at a
    # statement start) — not the word appearing inside a comment or a string.
    for f in plan-bug.sh plan-project.sh plan-resolve.sh plan-import.sh; do
        run grep -nE '^[[:space:]]*flock[[:space:]]' "$SCRIPTS/$f"
        [ "$status" -ne 0 ] || {
            echo "unexpected inline flock command in $f:" >&2
            echo "$output" >&2
            return 1
        }
    done
}

@test "all four consumer scripts source the shared helper" {
    for f in plan-bug.sh plan-project.sh plan-resolve.sh plan-import.sh; do
        grep -q 'source "\$DIR/lib/gitbug-store-lock.sh"' "$SCRIPTS/$f"
    done
}

@test "sourcing the helper twice is idempotent (source guard)" {
    run env bash -c '
        source "'"$HELPER"'"
        source "'"$HELPER"'"
        declare -F with_store_lock >/dev/null && declare -F with_gitbug_lock >/dev/null
    '
    [ "$status" -eq 0 ]
}

# =========================================================================
# BEHAVIOUR: the retry knobs the write path depends on survive extraction,
# driven directly through the extracted with_gitbug_lock.
# =========================================================================

@test "with_gitbug_lock (from the helper) retries a lock failure then succeeds" {
    STATE="$(mktemp)"
    printf '0' >"$STATE"
    run env GITBUG_LOCK_SLEEP=0 STATE="$STATE" bash -c '
        source "'"$HELPER"'"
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

@test "with_gitbug_lock (from the helper) does NOT retry a non-lock failure" {
    run env GITBUG_LOCK_SLEEP=0 bash -c '
        source "'"$HELPER"'"
        boom() { echo "bad bug id" >&2; return 3; }
        with_gitbug_lock boom
    '
    [ "$status" -eq 3 ]
    [[ "$output" == *"bad bug id"* ]]
}

# =========================================================================
# BEHAVIOUR: a concurrent projector READ + a status-flip WRITE both complete
# (no read-path deadlock) and the write lands. This is the D5 win the shared
# lock delivers — the read path (plan-project.sh) is now under the same lock.
# =========================================================================

@test "concurrent read (project ready) + write (phase-status) both complete, write lands" {
    gitbug_available || skip "git-bug not installed"
    setup_repo

    id="$(bash "$BUG" new --slug "$SLUG" --title "Lock fixture" \
        --type tooling --release patch --body "overview")"
    bash "$BUG" phase-add --plan "$id" --node alpha --body "## Goal"$'\n'"A."

    # Fire a projector READ and a status WRITE concurrently against the one store.
    # Before Phase 1 the read (plan-project.sh) was unlocked and could deadlock
    # against the write; now both serialize on the shared lock. Guard each with a
    # timeout so a regression that reintroduces the deadlock FAILS (hangs → non-zero)
    # rather than stalling the suite.
    tmo() { if command -v timeout >/dev/null; then timeout 30 "$@"; else "$@"; fi; }

    tmo bash "$PROJECT" ready "$id" >/dev/null &
    r=$!
    tmo bash "$BUG" phase-status --plan "$id" --node alpha --state complete &
    w=$!
    wait "$r"
    rc_r=$?
    wait "$w"
    rc_w=$?

    labels="$(git bug bug show "$id" --format json | jq -r '.labels[]?')"
    teardown_repo

    # Neither call hung (both returned within the timeout) …
    [ "$rc_r" -eq 0 ]
    [ "$rc_w" -eq 0 ]
    # … and the write landed intact.
    [[ "$labels" == *"phase/alpha:complete"* ]]
}

# =========================================================================
# BEHAVIOUR: the store lock is scoped to store access only. A call that fails
# argument validation must fail FAST without ever grabbing the shared flock —
# so a malformed op can never queue behind, or prolong, a lock hold. This is the
# scoping fix for the observed pileup (a bad `new` waiting on the store lock).
# =========================================================================

@test "a malformed call fails fast without grabbing the store lock" {
    command -v flock >/dev/null || skip "flock not installed"
    command -v timeout >/dev/null || skip "timeout not installed (cannot detect a block)"

    LOCK="$(mktemp)"
    # Hold the store lock EXCLUSIVELY in the background, then point plan-bug.sh at
    # that same lock file via GITBUG_STORE_LOCK. If a malformed `new` tried to take
    # the store lock, it would block on this holder until the timeout (regression);
    # because arg validation runs lock-free, it fails fast on the missing --slug.
    ( flock 9 && sleep 30 ) 9>"$LOCK" &
    holder=$!
    sleep 0.3 # let the holder acquire before we probe

    run env GITBUG_STORE_LOCK="$LOCK" timeout 5 bash "$BUG" new --title t --release patch
    kill "$holder" 2>/dev/null || true
    wait "$holder" 2>/dev/null || true # holder exits via SIGTERM (143) — not a failure
    rm -f "$LOCK"

    # exit 1 = fast arg-validation failure (correct); exit 124 = timeout = it
    # blocked on the held lock (the pre-fix behaviour this test guards against).
    [ "$status" -eq 1 ]
    [[ "$output" == *"--slug is required"* ]]
}
