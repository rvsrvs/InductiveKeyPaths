#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for plan-bug.sh import subcommand — the batch CRDT import path
# (Plan 2026-08-03-git-bug-import-batching-and-issue-skill-foundation, Phase 1,
# Decision D2).
#
# cmd_import batches all store writes for one plan (bug new + plan labels +
# N × (phase comment + phase label)) under a single with_gitbug_lock acquisition,
# collapsing the prior ~11 separate lock hits per plan into one CS.
#
# Four test cases:
#   dry-run output      — all planned ops printed in order; no store write
#   idempotent re-import — second call with same slug exits 0, lock not acquired
#   phase state round-trip — import then enumerate confirms labels match input
#   lock-release        — after import, lock is free (flock -n succeeds)
#
# The whole suite skips cleanly on a host without git-bug.

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    SCRIPT="$ROOT/.claude/scripts/plan-bug.sh"
    LABELS="$ROOT/.claude/scripts/plan-labels.sh"
    SLUG="2026-07-28-a-import-fixture"
    TYPE="tooling"
    RELEASE="patch"
}

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# A hermetic repo with a configured git-bug user. Mirrors setup_repo in
# plan-bug.bats: no push/fetch shim needed (import does not tag or push).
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

# write_phases_file <path> — write a two-phase fixture file.
#   phase-0: complete (root, no deps)
#   phase-1: not-started, depends on phase-0
write_phases_file() {
    local path="$1"
    printf 'phase-0 complete\n' >"$path"
    printf 'phase-1 not-started phase-0\n' >>"$path"
}

# labels_of <id> — newline-joined label set of a bug.
labels_of() {
    git bug bug show "$1" --format json | jq -r '.labels[]?'
}

# =========================================================================
# Argument guards (no git-bug needed)
# =========================================================================

@test "import: missing --slug → exit 1" {
    run "$BREW_BASH" "$SCRIPT" import --release patch --type tooling --phases-file /dev/null
    [ "$status" -eq 1 ]
    [[ "$output" == *"--slug"* ]]
}

@test "import: missing --release → exit 1" {
    run "$BREW_BASH" "$SCRIPT" import --slug "$SLUG" --type tooling --phases-file /dev/null
    [ "$status" -eq 1 ]
    [[ "$output" == *"--release"* ]]
}

@test "import: missing --phases-file → exit 1" {
    run "$BREW_BASH" "$SCRIPT" import --slug "$SLUG" --release patch --type tooling
    [ "$status" -eq 1 ]
    [[ "$output" == *"--phases-file"* ]]
}

@test "import: nonexistent --phases-file → exit 1" {
    run "$BREW_BASH" "$SCRIPT" import --slug "$SLUG" --release patch --type tooling \
        --phases-file /nonexistent/phases.txt
    [ "$status" -eq 1 ]
}

@test "import: bad --slug (not date-slug) → exit 1" {
    pf="$(mktemp)"
    write_phases_file "$pf"
    run "$BREW_BASH" "$SCRIPT" import --slug not-a-date --release patch --type tooling \
        --phases-file "$pf"
    rm -f "$pf"
    [ "$status" -eq 1 ]
}

@test "import: bad --type → exit 1" {
    pf="$(mktemp)"
    write_phases_file "$pf"
    run "$BREW_BASH" "$SCRIPT" import --slug "$SLUG" --release patch --type widget \
        --phases-file "$pf"
    rm -f "$pf"
    [ "$status" -eq 1 ]
}

# =========================================================================
# dry-run output — all ops printed in order, no store write
# =========================================================================

@test "import --dry-run prints all expected ops in order without writing to the store" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    pf="$(mktemp)"
    write_phases_file "$pf"
    run "$BREW_BASH" "$SCRIPT" import --dry-run \
        --slug "$SLUG" --release "$RELEASE" --type "$TYPE" --phases-file "$pf"
    rm -f "$pf"
    bug_count="$(git bug bug --format json 2>/dev/null | jq 'length')"
    teardown_repo
    [ "$status" -eq 0 ]
    # DRY-RUN header present
    [[ "$output" == *"DRY-RUN:"* ]]
    # Plan-level ops present
    [[ "$output" == *"git bug bug new"* ]]
    [[ "$output" == *"kind:plan"* ]]
    [[ "$output" == *"slug:$SLUG"* ]]
    [[ "$output" == *"type:$TYPE"* ]]
    [[ "$output" == *"release:$RELEASE"* ]]
    # Phase ops present for both phases
    [[ "$output" == *"phase-0"* ]]
    [[ "$output" == *"phase/phase-0:complete"* ]]
    [[ "$output" == *"phase-1"* ]]
    [[ "$output" == *"phase/phase-1:not-started"* ]]
    # No store write happened
    [ "$bug_count" -eq 0 ]
}

@test "import --dry-run with already-imported slug prints SKIP without touching store" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    pf="$(mktemp)"
    write_phases_file "$pf"
    # First import to establish the slug in the store.
    existing="$("$BREW_BASH" "$SCRIPT" import \
        --slug "$SLUG" --release "$RELEASE" --type "$TYPE" --phases-file "$pf")"
    run "$BREW_BASH" "$SCRIPT" import --dry-run \
        --slug "$SLUG" --release "$RELEASE" --type "$TYPE" --phases-file "$pf"
    rm -f "$pf"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"SKIP"* ]]
    [[ "$output" == *"$existing"* ]]
}

# =========================================================================
# idempotent re-import — second call exits 0, does not duplicate the bug
# =========================================================================

@test "import is idempotent: second call with same slug exits 0 and returns the same id" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    pf="$(mktemp)"
    write_phases_file "$pf"
    id1="$("$BREW_BASH" "$SCRIPT" import \
        --slug "$SLUG" --release "$RELEASE" --type "$TYPE" --phases-file "$pf")"
    id2="$("$BREW_BASH" "$SCRIPT" import \
        --slug "$SLUG" --release "$RELEASE" --type "$TYPE" --phases-file "$pf")"
    bug_count="$(git bug bug --format json |
        jq --arg s "slug:$SLUG" '[.[] | select(any(.labels[]?; . == $s))] | length')"
    rm -f "$pf"
    teardown_repo
    [ -n "$id1" ]
    [ "$id1" = "$id2" ]
    [ "$bug_count" -eq 1 ]
}

# =========================================================================
# phase state round-trip — import then enumerate confirms phase labels match
# =========================================================================

@test "import stores kind:plan/slug/type/release labels" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    pf="$(mktemp)"
    write_phases_file "$pf"
    id="$("$BREW_BASH" "$SCRIPT" import \
        --slug "$SLUG" --release "$RELEASE" --type "$TYPE" --phases-file "$pf")"
    labels="$(labels_of "$id")"
    rm -f "$pf"
    teardown_repo
    [ -n "$id" ]
    [[ "$labels" == *"kind:plan"* ]]
    [[ "$labels" == *"slug:$SLUG"* ]]
    [[ "$labels" == *"type:$TYPE"* ]]
    [[ "$labels" == *"release:$RELEASE"* ]]
}

@test "import phase round-trip: phase labels in store match phases-file input" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    pf="$(mktemp)"
    write_phases_file "$pf"
    id="$("$BREW_BASH" "$SCRIPT" import \
        --slug "$SLUG" --release "$RELEASE" --type "$TYPE" --phases-file "$pf")"
    labels="$(labels_of "$id")"
    rm -f "$pf"
    teardown_repo
    [ -n "$id" ]
    # phase-0: complete (from phases file)
    [[ "$labels" == *"phase/phase-0:complete"* ]]
    # phase-1: not-started (from phases file)
    [[ "$labels" == *"phase/phase-1:not-started"* ]]
    # No extra phase labels
    [[ "$labels" != *"phase/phase-2:"* ]]
}

@test "import phase round-trip: exactly one status label per phase" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    pf="$(mktemp)"
    write_phases_file "$pf"
    id="$("$BREW_BASH" "$SCRIPT" import \
        --slug "$SLUG" --release "$RELEASE" --type "$TYPE" --phases-file "$pf")"
    p0_count="$(git bug bug show "$id" --format json |
        jq -r '[.labels[] | select(startswith("phase/phase-0:"))] | length')"
    p1_count="$(git bug bug show "$id" --format json |
        jq -r '[.labels[] | select(startswith("phase/phase-1:"))] | length')"
    rm -f "$pf"
    teardown_repo
    [ "$p0_count" -eq 1 ]
    [ "$p1_count" -eq 1 ]
}

@test "import phase round-trip: phase-1 comment header records node and deps" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    pf="$(mktemp)"
    write_phases_file "$pf"
    id="$("$BREW_BASH" "$SCRIPT" import \
        --slug "$SLUG" --release "$RELEASE" --type "$TYPE" --phases-file "$pf")"
    # Parse the phase-1 node from its comment header.
    p1_header="$(git bug bug show "$id" --format json |
        jq -r '.comments[].message' | grep 'node: phase-1' | head -n1)"
    p1_node="$("$BREW_BASH" "$LABELS" parse-header --node "$p1_header")"
    p1_deps="$("$BREW_BASH" "$LABELS" parse-header --deps "$p1_header")"
    rm -f "$pf"
    teardown_repo
    [ "$p1_node" = "phase-1" ]
    [ "$p1_deps" = "phase-0" ]
}

# =========================================================================
# lock-release — after import the lock is free (flock -n succeeds)
# =========================================================================

@test "lock is free after import completes (no CS leak)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    pf="$(mktemp)"
    write_phases_file "$pf"
    "$BREW_BASH" "$SCRIPT" import \
        --slug "$SLUG" --release "$RELEASE" --type "$TYPE" --phases-file "$pf" >/dev/null
    # The store lock lives under the common git dir. A non-blocking flock -n
    # must succeed if cmd_import released the lock before returning.
    lock="$(git rev-parse --git-common-dir)/plan-bug-store.lock"
    run flock -n "$lock" -c "echo free"
    rm -f "$pf"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"free"* ]]
}

# =========================================================================
# Concurrency regression (fixed 2026-08-12): import previously ran outside the
# outer with_store_lock and its slug-existence check read a stale bulk listing,
# so two concurrent import calls for a never-before-seen slug could both create
# a plan-bug — 10 slugs in the production store ended up with 2-5 duplicate
# entries each from this exact defect (see duplicate-plan-bugs bugs filed
# 2026-08-12). This proves the fix: launch two import calls for the SAME new
# slug at once and assert exactly one plan-bug results.
# =========================================================================

@test "concurrent import of a never-before-seen slug creates exactly one plan-bug" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    pf1="$(mktemp)"
    pf2="$(mktemp)"
    write_phases_file "$pf1"
    write_phases_file "$pf2"

    "$BREW_BASH" "$SCRIPT" import --slug "$SLUG" --release "$RELEASE" --type "$TYPE" \
        --phases-file "$pf1" >"$TMP/out1.txt" 2>"$TMP/err1.txt" &
    pid1=$!
    "$BREW_BASH" "$SCRIPT" import --slug "$SLUG" --release "$RELEASE" --type "$TYPE" \
        --phases-file "$pf2" >"$TMP/out2.txt" 2>"$TMP/err2.txt" &
    pid2=$!
    wait "$pid1"
    wait "$pid2"

    id1="$(cat "$TMP/out1.txt")"
    id2="$(cat "$TMP/out2.txt")"
    ids="$(/opt/homebrew/bin/bash "$ROOT/.claude/scripts/plan-bug-enumerate.sh" --kind plan --status all |
        awk -F'\t' -v s="slug:$SLUG" '{n=split($3,l,","); for(i=1;i<=n;i++) if(l[i]==s) print $1}')"
    n_ids="$(printf '%s\n' "$ids" | grep -c .)"

    rm -f "$pf1" "$pf2"
    teardown_repo

    [ -n "$id1" ]
    [ -n "$id2" ]
    [ "$id1" = "$id2" ]
    [ "$n_ids" -eq 1 ]
}

# =========================================================================
# Stub-comment root-cause regression (bug 7b49bcc): _cmd_import_body used to
# write ONLY the write-once header as each phase's comment body during bulk
# import — the phase markdown was computed by the caller (for checklist_state)
# and then discarded, so every bulk-imported phase comment was a header-only
# stub (209 stubs across 27 plans at the time of the sweep). The fix adds an
# optional 4th phases-file field: a path to the phase's markdown block, which
# cmd_import now concatenates after the header, matching phase-add's shape.
# =========================================================================

# write_phases_file_with_blocks <path> <block0-file> <block1-file> — a two-phase
# fixture file where each phase's 4th field points at real markdown content.
write_phases_file_with_blocks() {
    local path="$1" block0="$2" block1="$3"
    printf 'phase-0 complete - %s\n' "$block0" >"$path"
    printf 'phase-1 not-started phase-0 %s\n' "$block1" >>"$path"
}

@test "import phase round-trip: phase comment body includes markdown, not just the header (bug 7b49bcc)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    pf="$(mktemp)"
    block0="$(mktemp)"
    block1="$(mktemp)"
    printf 'Phase-0 distinctive marker AAA111.\n- [x] done\n' >"$block0"
    printf 'Phase-1 distinctive marker BBB222.\n- [ ] pending\n' >"$block1"
    write_phases_file_with_blocks "$pf" "$block0" "$block1"
    id="$("$BREW_BASH" "$SCRIPT" import \
        --slug "$SLUG" --release "$RELEASE" --type "$TYPE" --phases-file "$pf")"
    comments="$(git bug bug show "$id" --format json | jq -r '.comments[].message')"
    rm -f "$pf" "$block0" "$block1"
    teardown_repo
    [ -n "$id" ]
    # Both headers are still present (write-once grammar untouched).
    [[ "$comments" == *"node: phase-0"* ]]
    [[ "$comments" == *"node: phase-1"* ]]
    # And now the markdown body is present too — not just the header stub.
    [[ "$comments" == *"AAA111"* ]]
    [[ "$comments" == *"BBB222"* ]]
}

@test "import phase round-trip: phase-1 header records deps correctly when a block-file follows it" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    pf="$(mktemp)"
    block0="$(mktemp)"
    block1="$(mktemp)"
    printf 'p0 body\n' >"$block0"
    printf 'p1 body\n' >"$block1"
    write_phases_file_with_blocks "$pf" "$block0" "$block1"
    id="$("$BREW_BASH" "$SCRIPT" import \
        --slug "$SLUG" --release "$RELEASE" --type "$TYPE" --phases-file "$pf")"
    p1_header="$(git bug bug show "$id" --format json |
        jq -r '.comments[].message' | grep 'node: phase-1' | head -n1)"
    p0_header="$(git bug bug show "$id" --format json |
        jq -r '.comments[].message' | grep 'node: phase-0' | head -n1)"
    p1_deps="$("$BREW_BASH" "$LABELS" parse-header --deps "$p1_header")"
    p0_deps="$("$BREW_BASH" "$LABELS" parse-header --deps "$p0_header")"
    rm -f "$pf" "$block0" "$block1"
    teardown_repo
    # phase-0 has no deps: the "-" placeholder must resolve to empty, not literal "-".
    [ "$p0_deps" = "" ]
    [ "$p1_deps" = "phase-0" ]
}

# =========================================================================
# Regression: git bug bug comment new -F <file> silently strips any line
# starting with '#' (git's comment-char convention) — a distinct, severe
# defect discovered while repairing bug 7b49bcc. cmd_import must pass phase
# bodies via -m, not -F, or '## Phase N' / '### Checklist' headings (used in
# 46+ real plan files) are silently destroyed on every bulk import.
# =========================================================================

@test "import: bulk-imported phase body preserves markdown headings (not stripped by -F)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    pf="$(mktemp)"
    block0="$(mktemp)"
    printf '## Phase 0 — Grammar\n\n### Checklist\n\n- [ ] a task\n' >"$block0"
    printf 'phase-0 not-started - %s\n' "$block0" >"$pf"
    id="$("$BREW_BASH" "$SCRIPT" import \
        --slug "$SLUG" --release "$RELEASE" --type "$TYPE" --phases-file "$pf")"
    body="$(git bug bug show "$id" --format json | jq -r '.comments[] | .message' | grep -A5 'node: phase-0')"
    rm -f "$pf" "$block0"
    teardown_repo
    [[ "$body" == *"## Phase 0 — Grammar"* ]]
    [[ "$body" == *"### Checklist"* ]]
}
