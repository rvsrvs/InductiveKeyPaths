#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/plan-bug-enumerate.sh — the reliable, kind-scoped
# ref-based enumeration of the git-bug store (Plan
# 2026-07-30-plan-tracking-store-health-and-shell-safety-hardening, Phase 2;
# bug aaf8251, Decision Log D3/D6).
#
# Three fixture approaches:
#
#   1. enter_fixture / leave_fixture (shared git-bug fixture, built once by
#      setup_file) — most git-bug-fixture tests share this one hermetic store.
#      Tests in this group are guarded by `gitbug_available || skip`.
#
#   2. setup_isolated_repo / teardown_isolated_repo (dedicated fresh git-bug
#      fixture) — for the one test that asserts a GLOBAL "the whole store has
#      no delineation violations" property, which the shared fixture cannot
#      satisfy once other tests have deliberately added malformed bugs to it.
#
#   3. setup_raw_repo / teardown_raw_repo (pure git fixtures) — no git-bug
#      process at all; creates refs/bugs/* and ops blobs directly via
#      git hash-object + git commit-tree + git update-ref.  Used for --status
#      tests, UTF-8 regression, and deep-chain reconstruction.  These tests run
#      even without git-bug installed.
#
# Coverage:
#   Argument/help guards (no repo needed)
#   Enumeration basics (git-bug fixture)
#   Kind filter / delineation contract D6 (git-bug fixture)
#   Label filter (git-bug fixture)
#   Status filter --status open|closed|all (raw fixture)
#   TSV format, field correctness (raw fixture)
#   UTF-8 multi-byte in title (raw fixture)
#   Multi-commit chain reconstruction (raw fixture)
#   Strict delineation violations (git-bug fixture + raw fixture)
#   Performance gate: live store completes in < 8 s (real repo)

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 || { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# _build_gitbug_fixture <dir> — shared mechanism behind both the file-level
# shared fixture (setup_file) and the one dedicated isolated fixture below.
# Never fails the caller: swallows a missing-git-bug host so setup_file can
# stay a no-op (individual tests still gate on gitbug_available || skip).
_build_gitbug_fixture() {
    local dir="$1"
    (
        cd "$dir" || exit 1
        "$REAL_GIT" init -q
        "$REAL_GIT" config user.email t@t.local
        "$REAL_GIT" config user.name "Test Suite"
        "$REAL_GIT" config commit.gpgsign false
        "$REAL_GIT" commit -q --allow-empty -m init
        git bug user new --non-interactive --email t@t.local --name "Test Suite" >/dev/null 2>&1
    ) || true
    mkdir -p "$dir/bin"
    cat >"$dir/bin/git" <<SHIM
#!/usr/bin/env bash
if [[ "\$1" == push || "\$1" == fetch ]]; then exit 0; fi
exec "$REAL_GIT" "\$@"
SHIM
    chmod +x "$dir/bin/git"
}

# setup_file runs ONCE for the whole file (bats-core), in a separate process from
# every setup()/@test/teardown() — builds the hermetic repo once into
# $BATS_FILE_TMPDIR instead of every git-bug-fixture test separately paying
# git-init + a cold `git bug user new`. Most tests here only assert their own
# uniquely-IDed bug is present/absent — safe to share. Two exceptions handled
# below: the stable-TSV test greps its own bug's line out of a now-possibly-
# multi-row store before checking columns; the "--strict still exits 0 when
# every bug is well-delineated" test asserts a GLOBAL store property (no
# violations anywhere) that two earlier tests deliberately violate by design
# (they create a kindless bug and a dual-kind bug) — that one test keeps its
# own dedicated, isolated fresh fixture instead of the shared one.
setup_file() {
    gitbug_available || return 0
    REAL_GIT="$(command -v git)"
    _build_gitbug_fixture "$BATS_FILE_TMPDIR"
    return 0
}

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    ENUM="$ROOT/.claude/scripts/plan-bug-enumerate.sh"
}

# enter_fixture / leave_fixture — cd + PATH into the already-initialized
# file-level fixture (built once by setup_file). No init work happens here.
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

# setup_isolated_repo / teardown_isolated_repo — a dedicated, NOT-shared fresh
# fixture for the one test that must assert a global "the whole store is
# clean" property and therefore cannot use the shared, already-populated
# file-level fixture.
setup_isolated_repo() {
    ISO_TMP="$(mktemp -d)"
    ISO_OLD_PWD="$PWD"
    ISO_OLD_PATH="$PATH"
    REAL_GIT="$(command -v git)"
    _build_gitbug_fixture "$ISO_TMP"
    PATH="$ISO_TMP/bin:$ISO_OLD_PATH"
    cd "$ISO_TMP" || return 1
}

teardown_isolated_repo() {
    cd "$ISO_OLD_PWD" || return 1
    PATH="$ISO_OLD_PATH"
    rm -rf "$ISO_TMP"
    unset ISO_TMP ISO_OLD_PWD ISO_OLD_PATH
}

# new_bug <title> [label...] — create a bug via git-bug, echo its short id.
new_bug() {
    local title="$1"
    shift
    local id
    id="$(git bug bug new --non-interactive -t "$title" -m body | head -n1 | awk '{print $1}')"
    [[ -n "$id" ]] || return 1
    [[ $# -gt 0 ]] && git bug bug label new "$id" "$@" >/dev/null
    printf '%s' "$id"
}

# ---------------------------------------------------------------------------
# Raw git fixture helpers (no git-bug; create ops blobs directly)
# ---------------------------------------------------------------------------

setup_raw_repo() {
    RAW_TMP="$(mktemp -d)"
    _RAW_OLD_PWD="$PWD"
    _RAW_REAL_GIT="$(command -v git)"
    "$_RAW_REAL_GIT" -C "$RAW_TMP" init -q
    "$_RAW_REAL_GIT" -C "$RAW_TMP" config user.email t@t.local
    "$_RAW_REAL_GIT" -C "$RAW_TMP" config user.name "Test Suite"
    "$_RAW_REAL_GIT" -C "$RAW_TMP" config commit.gpgsign false
    "$_RAW_REAL_GIT" -C "$RAW_TMP" commit -q --allow-empty -m init
    cd "$RAW_TMP" || return 1
}

teardown_raw_repo() {
    cd "$_RAW_OLD_PWD" || return 1
    rm -rf "$RAW_TMP"
    unset RAW_TMP _RAW_OLD_PWD _RAW_REAL_GIT
}

# _raw_author — minimal author JSON used by all raw ops blobs
_raw_author='{"id":"test-id","human_id":"test","name":"Test","login":"test","avatar_url":""}'

# make_bug_ref <bug_id> <title> [label...]
# Creates a refs/bugs/<bug_id> entry in the current raw repo.
# Chain: root CreateOp commit; optional second commit with SetLabelOp.
make_bug_ref() {
    local bug_id="$1" title="$2"
    shift 2
    local -a labels=("$@")

    # Escape double quotes in title for JSON
    local jtitle="${title//\"/\\\"}"

    local create_blob
    create_blob=$(printf '{"author":%s,"ops":[{"type":1,"timestamp":1700000000,"nonce":"dA==","title":"%s","message":"","files":null}]}' \
        "$_raw_author" "$jtitle")
    local c_sha
    c_sha=$(printf '%s' "$create_blob" | git hash-object --stdin -w)

    local tree1
    tree1=$(printf '100644 blob %s\tops\n' "$c_sha" | git mktree)
    local commit1
    commit1=$(GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t \
        GIT_AUTHOR_DATE='1700000000 +0000' GIT_COMMITTER_DATE='1700000000 +0000' \
        git commit-tree "$tree1" -m 'CreateOp')

    local head="$commit1"

    if ((${#labels[@]} > 0)); then
        local labels_json
        labels_json=$(printf '"%s",' "${labels[@]}")
        labels_json="[${labels_json%,}]"

        local label_blob
        label_blob=$(printf '{"author":%s,"ops":[{"type":5,"timestamp":1700000001,"added":%s,"removed":[]}]}' \
            "$_raw_author" "$labels_json")
        local l_sha
        l_sha=$(printf '%s' "$label_blob" | git hash-object --stdin -w)

        local tree2
        tree2=$(printf '100644 blob %s\tops\n' "$l_sha" | git mktree)
        local commit2
        commit2=$(GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t \
            GIT_AUTHOR_DATE='1700000001 +0000' GIT_COMMITTER_DATE='1700000001 +0000' \
            git commit-tree "$tree2" -p "$commit1" -m 'SetLabelOp')
        head="$commit2"
    fi

    git update-ref "refs/bugs/$bug_id" "$head"
}

# close_bug_ref <bug_id>
# Appends a SetStatusOp (status=2/closed) commit to an existing raw bug ref.
close_bug_ref() {
    local bug_id="$1"
    local current_head
    current_head=$(git rev-parse "refs/bugs/$bug_id")

    # type:4 is SetStatusOp (verified against the real git-bug binary: creating
    # a bug then `git bug bug status close` writes an ops blob with "type":4;
    # type:3 is AddCommentOp, type:1 is CreateOp, type:5 is SetLabelOp — a
    # prior version of this fixture used the wrong number (3), which silently
    # made every "closed" fixture bug indistinguishable from an open one).
    local status_blob
    status_blob=$(printf '{"author":%s,"ops":[{"type":4,"timestamp":1700000002,"nonce":"cw==","status":2}]}' \
        "$_raw_author")
    local s_sha
    s_sha=$(printf '%s' "$status_blob" | git hash-object --stdin -w)

    local tree
    tree=$(printf '100644 blob %s\tops\n' "$s_sha" | git mktree)
    local close_commit
    close_commit=$(GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t \
        GIT_AUTHOR_DATE='1700000002 +0000' GIT_COMMITTER_DATE='1700000002 +0000' \
        git commit-tree "$tree" -p "$current_head" -m 'SetStatusOp closed')

    git update-ref "refs/bugs/$bug_id" "$close_commit"
}

# =========================================================================
# Argument / help guards (no repo needed)
# =========================================================================

@test "enumerate: unknown argument → exit 1" {
    run "$BREW_BASH" "$ENUM" --frobnicate
    [ "$status" -eq 1 ]
}

@test "enumerate: bad --kind → exit 1" {
    run "$BREW_BASH" "$ENUM" --kind widget
    [ "$status" -eq 1 ]
}

@test "enumerate: bad --status → exit 1" {
    run "$BREW_BASH" "$ENUM" --status maybe
    [ "$status" -eq 1 ]
}

@test "enumerate: --help → usage, exit 1" {
    run "$BREW_BASH" "$ENUM" --help
    [ "$status" -eq 1 ]
    [[ "$output" == *"--status"* ]]
}

# =========================================================================
# Empty store (raw fixture — no git-bug needed)
# =========================================================================

@test "enumerate: empty store → exit 0, no output" {
    setup_raw_repo
    run "$BREW_BASH" "$ENUM"
    teardown_raw_repo
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

# =========================================================================
# TSV format and field correctness (raw fixture)
# =========================================================================

@test "enumerate: output is tab-separated, 4 columns" {
    setup_raw_repo
    local id
    id="aaaa$(printf '%060d' 1)"
    make_bug_ref "$id" "A test bug title" kind:bug
    run "$BREW_BASH" "$ENUM" --kind bug
    teardown_raw_repo
    [ "$status" -eq 0 ]
    local col1 col2 col3 col4
    col1=$(printf '%s' "$output" | cut -f1)
    col2=$(printf '%s' "$output" | cut -f2)
    col3=$(printf '%s' "$output" | cut -f3)
    col4=$(printf '%s' "$output" | cut -f4)
    [ "$col1" = "$id" ]
    [ "$col2" = "open" ]
    [[ "$col3" == *"kind:bug"* ]]
    [ "$col4" = "A test bug title" ]
}

@test "enumerate: open bug has status=open in column 2" {
    setup_raw_repo
    local id
    id="bbbb$(printf '%060d' 1)"
    make_bug_ref "$id" "open entry" kind:bug
    run "$BREW_BASH" "$ENUM" --kind bug
    teardown_raw_repo
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | cut -f2)" = "open" ]
}

@test "enumerate: labels are comma-joined and sorted in column 3" {
    setup_raw_repo
    local id
    id="cccc$(printf '%060d' 1)"
    make_bug_ref "$id" "labelled bug" kind:bug priority:high deferred
    run "$BREW_BASH" "$ENUM" --kind bug
    teardown_raw_repo
    [ "$status" -eq 0 ]
    local labels
    labels=$(printf '%s' "$output" | cut -f3)
    # Labels should be sorted; deferred < kind:bug < priority:high alphabetically
    [ "$labels" = "deferred,kind:bug,priority:high" ]
}

# =========================================================================
# Status filter (raw fixture — no git-bug needed)
# =========================================================================

@test "enumerate: --status open (default) excludes closed bugs" {
    setup_raw_repo
    local open_id closed_id
    open_id="dddd$(printf '%060d' 1)"
    closed_id="dddd$(printf '%060d' 2)"
    make_bug_ref "$open_id" "open bug" kind:bug
    make_bug_ref "$closed_id" "closed bug" kind:bug
    close_bug_ref "$closed_id"
    run "$BREW_BASH" "$ENUM" --kind bug
    teardown_raw_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"$open_id"* ]]
    [[ "$output" != *"$closed_id"* ]]
}

@test "enumerate: --status open explicitly is same as default" {
    setup_raw_repo
    local open_id closed_id
    open_id="eeee$(printf '%060d' 1)"
    closed_id="eeee$(printf '%060d' 2)"
    make_bug_ref "$open_id" "open bug" kind:bug
    make_bug_ref "$closed_id" "closed bug" kind:bug
    close_bug_ref "$closed_id"
    run "$BREW_BASH" "$ENUM" --kind bug --status open
    teardown_raw_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"$open_id"* ]]
    [[ "$output" != *"$closed_id"* ]]
}

@test "enumerate: --status closed shows only closed bugs" {
    setup_raw_repo
    local open_id closed_id
    open_id="ffff$(printf '%060d' 1)"
    closed_id="ffff$(printf '%060d' 2)"
    make_bug_ref "$open_id" "open bug" kind:bug
    make_bug_ref "$closed_id" "closed bug" kind:bug
    close_bug_ref "$closed_id"
    run "$BREW_BASH" "$ENUM" --kind bug --status closed
    teardown_raw_repo
    [ "$status" -eq 0 ]
    [[ "$output" != *"$open_id"* ]]
    [[ "$output" == *"$closed_id"* ]]
    [ "$(printf '%s' "$output" | cut -f2)" = "closed" ]
}

@test "enumerate: --status all includes both open and closed bugs" {
    setup_raw_repo
    local open_id closed_id
    open_id="gggg$(printf '%060d' 1)"
    closed_id="gggg$(printf '%060d' 2)"
    make_bug_ref "$open_id" "open bug" kind:bug
    make_bug_ref "$closed_id" "closed bug" kind:bug
    close_bug_ref "$closed_id"
    run "$BREW_BASH" "$ENUM" --kind bug --status all
    teardown_raw_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"$open_id"* ]]
    [[ "$output" == *"$closed_id"* ]]
    [ "$(printf '%s\n' "$output" | wc -l | tr -d ' ')" -eq 2 ]
}

@test "enumerate: --status all with no --kind returns plans and bugs" {
    setup_raw_repo
    local bug_id plan_id
    bug_id="hhhh$(printf '%060d' 1)"
    plan_id="hhhh$(printf '%060d' 2)"
    make_bug_ref "$bug_id" "a bug" kind:bug
    make_bug_ref "$plan_id" "a plan" kind:plan
    run "$BREW_BASH" "$ENUM" --status all
    teardown_raw_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"$bug_id"* ]]
    [[ "$output" == *"$plan_id"* ]]
}

# =========================================================================
# UTF-8 multi-byte title (raw fixture)
# =========================================================================

@test "enumerate: multi-byte UTF-8 in title does not corrupt output" {
    # Em dash (U+2014, 3 bytes) and other non-ASCII in title
    setup_raw_repo
    local id
    id="utf8$(printf '%060d' 1)"
    make_bug_ref "$id" "result — summarize (naïve approach)" kind:bug
    run "$BREW_BASH" "$ENUM" --kind bug
    teardown_raw_repo
    [ "$status" -eq 0 ]
    [ "$(printf '%s\n' "$output" | wc -l | tr -d ' ')" -eq 1 ]
    local title
    title=$(printf '%s' "$output" | cut -f4)
    [ "$title" = "result — summarize (naïve approach)" ]
}

# =========================================================================
# Multi-commit chain reconstruction (raw fixture)
# =========================================================================

@test "enumerate: closed status from a 3-commit chain is reconstructed correctly" {
    # Chain: CreateOp → SetLabelOp → SetStatusOp(closed)
    setup_raw_repo
    local id
    id="deep$(printf '%060d' 1)"
    make_bug_ref "$id" "deep chain bug" kind:bug
    close_bug_ref "$id"
    # Default (--status open) should NOT show it
    run "$BREW_BASH" "$ENUM" --kind bug
    teardown_raw_repo
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "enumerate: label from second commit survives into final label set" {
    setup_raw_repo
    local id
    id="lbl0$(printf '%060d' 1)"
    make_bug_ref "$id" "labelled later" kind:bug priority:med
    run "$BREW_BASH" "$ENUM" --kind bug
    teardown_raw_repo
    [ "$status" -eq 0 ]
    local labels
    labels=$(printf '%s' "$output" | cut -f3)
    [[ "$labels" == *"kind:bug"* ]]
    [[ "$labels" == *"priority:med"* ]]
}

# =========================================================================
# Kind filter / delineation contract D6 (git-bug fixture)
# =========================================================================

@test "enumerate lists every seeded bug from refs" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    p="$(new_bug "a plan" kind:plan slug:2026-07-30-x)"
    b="$(new_bug "a bug" kind:bug)"
    run "$BREW_BASH" "$ENUM"
    leave_fixture
    [ "$status" -eq 0 ]
    [[ "$output" == *"$p"* ]]
    [[ "$output" == *"$b"* ]]
}

@test "enumerate --kind bug excludes a kind:plan bug" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    p="$(new_bug "a plan" kind:plan)"
    b="$(new_bug "a bug" kind:bug)"
    run "$BREW_BASH" "$ENUM" --kind bug
    leave_fixture
    [ "$status" -eq 0 ]
    [[ "$output" == *"$b"* ]]
    [[ "$output" != *"$p"* ]]
}

@test "enumerate --kind plan excludes a kind:bug bug (delineation is symmetric)" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    p="$(new_bug "a plan" kind:plan)"
    b="$(new_bug "a bug" kind:bug)"
    run "$BREW_BASH" "$ENUM" --kind plan
    leave_fixture
    [ "$status" -eq 0 ]
    [[ "$output" == *"$p"* ]]
    [[ "$output" != *"$b"* ]]
}

# =========================================================================
# Label filter (git-bug fixture)
# =========================================================================

@test "enumerate --label restricts to bugs carrying the exact label" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    landed="$(new_bug "landed plan" kind:plan landed:0.1.0)"
    open="$(new_bug "open plan" kind:plan)"
    run "$BREW_BASH" "$ENUM" --kind plan --label landed:0.1.0
    leave_fixture
    [ "$status" -eq 0 ]
    [[ "$output" == *"$landed"* ]]
    [[ "$output" != *"$open"* ]]
}

# Label filter + status filter combined (raw fixture)
@test "enumerate: --label and --status together narrow correctly" {
    setup_raw_repo
    local id1 id2
    id1="lbls$(printf '%060d' 1)"
    id2="lbls$(printf '%060d' 2)"
    make_bug_ref "$id1" "high open" kind:bug priority:high
    make_bug_ref "$id2" "high closed" kind:bug priority:high
    close_bug_ref "$id2"
    run "$BREW_BASH" "$ENUM" --kind bug --label priority:high --status open
    teardown_raw_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"$id1"* ]]
    [[ "$output" != *"$id2"* ]]
}

# =========================================================================
# TSV format via git-bug fixture
# =========================================================================

@test "enumerate emits a stable TSV: id, status, labels-csv, title" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    short="$(new_bug "plan title" kind:plan slug:2026-07-30-y)"
    run "$BREW_BASH" "$ENUM" --kind plan
    leave_fixture
    [ "$status" -eq 0 ]
    # The shared fixture may carry other kind:plan bugs from earlier tests —
    # scope down to this test's own bug's row before checking columns.
    line="$(printf '%s\n' "$output" | grep -F "$short")"
    [ -n "$line" ]
    col1="$(printf '%s' "$line" | cut -f1)"
    col2="$(printf '%s' "$line" | cut -f2)"
    col4="$(printf '%s' "$line" | cut -f4)"
    [[ "$col1" == "$short"* ]]
    [ "$col2" = "open" ]
    [ "$col4" = "plan title" ]
    [[ "$(printf '%s' "$line" | cut -f3)" == *"kind:plan"* ]]
    [[ "$(printf '%s' "$line" | cut -f3)" == *"slug:2026-07-30-y"* ]]
}

# =========================================================================
# Delineation violations under --strict
# =========================================================================

@test "enumerate --strict flags a kindless bug and exits 2" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    kindless="$(new_bug "no discriminator")"
    run "$BREW_BASH" "$ENUM" --strict
    leave_fixture
    [ "$status" -eq 2 ]
    [[ "$output" == *"DELINEATION-VIOLATION=${kindless}"* ]]
    [[ "$output" == *"no kind: discriminator"* ]]
}

@test "enumerate --strict flags a dual-kind bug and exits 2" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    dual="$(new_bug "both kinds" kind:plan kind:bug)"
    run "$BREW_BASH" "$ENUM" --strict
    leave_fixture
    [ "$status" -eq 2 ]
    [[ "$output" == *"DELINEATION-VIOLATION=${dual}"* ]]
    [[ "$output" == *"both kind:plan and kind:bug"* ]]
}

@test "enumerate WITHOUT --strict is silent on a kindless bug and exits 0" {
    gitbug_available || skip "git-bug not installed"
    enter_fixture
    kindless="$(new_bug "no discriminator")"
    run "$BREW_BASH" "$ENUM"
    leave_fixture
    [ "$status" -eq 0 ]
    [[ "$output" != *"DELINEATION-VIOLATION"* ]]
    [[ "$output" == *"$kindless"* ]]
}

@test "enumerate --strict still exits 0 when every bug is well-delineated" {
    # This asserts a GLOBAL store property (no violations anywhere) — the
    # shared fixture already carries a kindless bug and a dual-kind bug from
    # earlier tests by design, so this one test uses its own dedicated,
    # genuinely-clean fixture instead.
    gitbug_available || skip "git-bug not installed"
    setup_isolated_repo
    new_bug "a plan" kind:plan >/dev/null
    new_bug "a bug" kind:bug >/dev/null
    run "$BREW_BASH" "$ENUM" --strict
    teardown_isolated_repo
    [ "$status" -eq 0 ]
    [[ "$output" != *"DELINEATION-VIOLATION"* ]]
}

# Strict + raw fixture (kindless in raw store)
@test "enumerate --strict flags kindless raw-fixture bug, exits 2" {
    setup_raw_repo
    local id
    id="kndl$(printf '%060d' 1)"
    make_bug_ref "$id" "no kind label" # no label args → no kind:
    run "$BREW_BASH" "$ENUM" --strict
    teardown_raw_repo
    [ "$status" -eq 2 ]
    [[ "$output" == *"DELINEATION-VIOLATION=${id}"* ]]
    [[ "$output" == *"no kind: discriminator"* ]]
}

# =========================================================================
# Performance gate (live repo — not a fixture)
# =========================================================================

@test "enumerate --kind bug completes in < 8 seconds on live store" {
    # Runs against the actual project repo's bug store.
    git for-each-ref --format='x' 'refs/bugs/*' | grep -q . || skip "empty bug store"
    local start_s=$SECONDS
    run "$BREW_BASH" "$ENUM" --kind bug
    local elapsed=$((SECONDS - start_s))
    [ "$status" -eq 0 ]
    ((elapsed < 8)) || {
        echo "SLOW: took ${elapsed}s (limit 8s)"
        false
    }
}
