#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for plan-archive/scripts/plan-index.sh
load 'lib/test-utils.bash'
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup()    { setup_fixture; }
teardown() { teardown_fixture; }

# ---------------------------------------------------------------------------
# init
# ---------------------------------------------------------------------------

@test "init: creates plans/INDEX.md" {
    rm -f "$FIXTURE_ROOT/plans/INDEX.md"
    run "$BREW_BASH" "$PLAN_INDEX" init
    [ "$status" -eq 0 ]
    [ -f "$FIXTURE_ROOT/plans/INDEX.md" ]
}

@test "init: created file has header row" {
    "$BREW_BASH" "$PLAN_INDEX" init
    grep -q "| Plan | Title |" "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "init: hybrid banner under empty store (3c9625e)" {
    rm -f "$FIXTURE_ROOT/plans/INDEX.md"
    "$BREW_BASH" "$PLAN_INDEX" init
    grep -qF "Hybrid INDEX ledger" "$FIXTURE_ROOT/plans/INDEX.md"
    grep -qF "plan-index.sh" "$FIXTURE_ROOT/plans/INDEX.md"
    # Must NOT claim pure projection under an empty/partial store.
    ! grep -qF "do not edit by hand" "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "add: stamps hybrid banner with store-vs-file counts on file path" {
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 2026-08-01-banner-test "Banner Test" --release patch
    grep -qF "Hybrid INDEX ledger" "$FIXTURE_ROOT/plans/INDEX.md"
    grep -qE "bug\(s\) vs .* schedulable plan file\(s\)" "$FIXTURE_ROOT/plans/INDEX.md"
    ! grep -qF "do not edit by hand" "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "init: idempotent — second call does not corrupt" {
    "$BREW_BASH" "$PLAN_INDEX" init
    local before; before=$(cat "$FIXTURE_ROOT/plans/INDEX.md")
    "$BREW_BASH" "$PLAN_INDEX" init
    local after; after=$(cat "$FIXTURE_ROOT/plans/INDEX.md")
    [ "$before" = "$after" ]
}

@test "init: creates plans/ directory if missing" {
    rm -rf "$FIXTURE_ROOT/plans"
    run "$BREW_BASH" "$PLAN_INDEX" init
    [ "$status" -eq 0 ]
    [ -d "$FIXTURE_ROOT/plans" ]
}

# ---------------------------------------------------------------------------
# add — basic insertion
# ---------------------------------------------------------------------------

@test "add: exit 0" {
    "$BREW_BASH" "$PLAN_INDEX" init
    run "$BREW_BASH" "$PLAN_INDEX" add 3 "Title" "0.3.0"
    [ "$status" -eq 0 ]
}

@test "add: row appears in INDEX.md" {
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 3 "Title" "0.3.0"
    grep -q "\[3\](Plan3.md)" "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "add: status is in-progress" {
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 3 "Title" "0.3.0"
    grep -q "in-progress" "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "add: row has 5 columns" {
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 3 "Title" "0.3.0"
    local row; row=$(grep "\[3\](Plan3.md)" "$FIXTURE_ROOT/plans/INDEX.md")
    # Count pipes: a 5-column row has 6 pipes
    local pipes; pipes=$(echo "$row" | tr -cd '|' | wc -c | tr -d ' ')
    [ "$pipes" -eq 6 ]
}

# ---------------------------------------------------------------------------
# add — release kind (preferred form) + back-compat
# ---------------------------------------------------------------------------

@test "add --release: records a pending version (kind not stored in INDEX)" {
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 4 "Title" --release minor
    local row; row=$(grep "\[4\](Plan4.md)" "$FIXTURE_ROOT/plans/INDEX.md")
    [[ "$row" == *"— (pending)"* ]]
    [[ "$row" == *"in-progress"* ]]
    # The release kind lives in the plan file header, not INDEX — no kind cell.
    [[ "$row" != *"| minor |"* ]]
}

@test "add --release: each kind is accepted (pending row inserted)" {
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 4 "Maj" --release major
    "$BREW_BASH" "$PLAN_INDEX" add 5 "Pat" --release patch
    grep -q "\[4\](Plan4.md).*— (pending).*in-progress" "$FIXTURE_ROOT/plans/INDEX.md"
    grep -q "\[5\](Plan5.md).*— (pending).*in-progress" "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "add --release: invalid kind exits 1" {
    "$BREW_BASH" "$PLAN_INDEX" init
    run "$BREW_BASH" "$PLAN_INDEX" add 4 "Title" --release huge
    [ "$status" -eq 1 ]
}

@test "add: back-compat literal version" {
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 3 "Title" "0.3.0"
    local row; row=$(grep "\[3\](Plan3.md)" "$FIXTURE_ROOT/plans/INDEX.md")
    [[ "$row" == *"| 0.3.0 |"* ]]
    [[ "$row" == *"in-progress"* ]]
}

@test "add: missing version and release exits 1" {
    "$BREW_BASH" "$PLAN_INDEX" init
    run "$BREW_BASH" "$PLAN_INDEX" add 3 "Title"
    [ "$status" -eq 1 ]
}

@test "add: idempotent — duplicate add is silent no-op" {
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 3 "Title" "0.3.0"
    local before; before=$(cat "$FIXTURE_ROOT/plans/INDEX.md")
    run "$BREW_BASH" "$PLAN_INDEX" add 3 "Different Title" "0.3.0"
    [ "$status" -eq 0 ]
    local after; after=$(cat "$FIXTURE_ROOT/plans/INDEX.md")
    [ "$before" = "$after" ]
}

# ---------------------------------------------------------------------------
# add — Dewey-decimal ordering
# ---------------------------------------------------------------------------

@test "add: 2 < 3 (integer order)" {
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 3 "Three" "0.3.0"
    "$BREW_BASH" "$PLAN_INDEX" add 2 "Two"   "0.2.0"
    local lines; lines=$(grep -n "Plan" "$FIXTURE_ROOT/plans/INDEX.md")
    local line2; line2=$(echo "$lines" | grep "\[2\]" | cut -d: -f1)
    local line3; line3=$(echo "$lines" | grep "\[3\]" | cut -d: -f1)
    [ "$line2" -lt "$line3" ]
}

@test "add: 2.1 < 2.2 < 3 (decimal sub-plan order)" {
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 3   "Three"      "0.3.0"
    "$BREW_BASH" "$PLAN_INDEX" add 2.2 "Two-Two"    "0.2.2"
    "$BREW_BASH" "$PLAN_INDEX" add 2.1 "Two-One"    "0.2.1"
    local out; out=$(grep -n "Plan[0-9]" "$FIXTURE_ROOT/plans/INDEX.md")
    local l21; l21=$(echo "$out" | grep "\[2.1\]" | cut -d: -f1)
    local l22; l22=$(echo "$out" | grep "\[2.2\]" | cut -d: -f1)
    local l3;  l3=$(echo  "$out" | grep "\[3\]"   | cut -d: -f1)
    [ "$l21" -lt "$l22" ]
    [ "$l22" -lt "$l3"  ]
}

@test "add: 4a < 4b (letter suffix order)" {
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 4b "Four-B" "0.4.2"
    "$BREW_BASH" "$PLAN_INDEX" add 4a "Four-A" "0.4.1"
    local out; out=$(grep -n "Plan4" "$FIXTURE_ROOT/plans/INDEX.md")
    local la; la=$(echo "$out" | grep "\[4a\]" | cut -d: -f1)
    local lb; lb=$(echo "$out" | grep "\[4b\]" | cut -d: -f1)
    [ "$la" -lt "$lb" ]
}

@test "add: 2.5 < 2.6 < 2.51 (numeric component comparison)" {
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 2.51 "Two-51" "0.2.51"
    "$BREW_BASH" "$PLAN_INDEX" add 2.6  "Two-6"  "0.2.6"
    "$BREW_BASH" "$PLAN_INDEX" add 2.5  "Two-5"  "0.2.5"
    local out; out=$(grep -n "Plan2\." "$FIXTURE_ROOT/plans/INDEX.md")
    local l5;  l5=$(echo  "$out" | grep "\[2.5\]"  | cut -d: -f1)
    local l6;  l6=$(echo  "$out" | grep "\[2.6\]"  | cut -d: -f1)
    local l51; l51=$(echo "$out" | grep "\[2.51\]" | cut -d: -f1)
    [ "$l5"  -lt "$l6"  ]
    [ "$l6"  -lt "$l51" ]
}

# ---------------------------------------------------------------------------
# add — date-slug labels (Plan 3.8) + mixed-form ordering
# ---------------------------------------------------------------------------

@test "add: date-slug row uses [<slug>](<slug>.md) link" {
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 2026-07-27-affine-traversal "Affine Traversal" --release patch
    grep -qF "[2026-07-27-affine-traversal](2026-07-27-affine-traversal.md)" \
        "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "add: date-slug row records a pending version (kind not stored in INDEX)" {
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 2026-07-27-affine-traversal "Affine Traversal" --release patch
    local row; row=$(grep -F "2026-07-27-affine-traversal.md" "$FIXTURE_ROOT/plans/INDEX.md")
    [[ "$row" == *"— (pending)"* ]]
    [[ "$row" == *"in-progress"* ]]
    [[ "$row" != *"| patch |"* ]]
}

@test "add: duplicate date-slug is a silent no-op" {
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 2026-07-27-affine-traversal "Affine" --release patch
    local before; before=$(cat "$FIXTURE_ROOT/plans/INDEX.md")
    run "$BREW_BASH" "$PLAN_INDEX" add 2026-07-27-affine-traversal "Other" --release patch
    [ "$status" -eq 0 ]
    local after; after=$(cat "$FIXTURE_ROOT/plans/INDEX.md")
    [ "$before" = "$after" ]
}

@test "add: two date-slugs order chronologically" {
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 2026-08-01-later   "Later"   --release patch
    "$BREW_BASH" "$PLAN_INDEX" add 2026-07-27-earlier "Earlier" --release patch
    local out; out=$(grep -n "\.md)" "$FIXTURE_ROOT/plans/INDEX.md")
    local le; le=$(echo "$out" | grep "2026-07-27-earlier" | cut -d: -f1)
    local ll; ll=$(echo "$out" | grep "2026-08-01-later"   | cut -d: -f1)
    [ "$le" -lt "$ll" ]
}

@test "add: mixed-form — date-slugs precede residual Dewey (OQ2)" {
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 3.8 "Dewey Boundary" --release patch
    "$BREW_BASH" "$PLAN_INDEX" add 2026-07-27-affine "Affine" --release patch
    local out; out=$(grep -n "\.md)" "$FIXTURE_ROOT/plans/INDEX.md")
    local lslug; lslug=$(echo "$out" | grep "2026-07-27-affine" | cut -d: -f1)
    local ldewey; ldewey=$(echo "$out" | grep "\[3.8\](Plan3.8.md)" | cut -d: -f1)
    [ "$lslug" -lt "$ldewey" ]
}

# ---------------------------------------------------------------------------
# complete
# ---------------------------------------------------------------------------

@test "complete: status changes to 'complete'" {
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 3 "Title" "0.3.0"
    "$BREW_BASH" "$PLAN_INDEX" complete 3 \
        "https://github.com/test/repo/releases/tag/0.3.0"
    grep -q "| \[3\].*| complete |" "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "complete: tag link uses basename of tag_url as label" {
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 3 "Title" "0.3.0"
    "$BREW_BASH" "$PLAN_INDEX" complete 3 \
        "https://github.com/test/repo/releases/tag/0.3.0"
    grep -q "\[0.3.0\](https://github.com/test/repo/releases/tag/0.3.0)" \
        "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "complete: fills Version column from the tag URL basename" {
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 4 "Title" --release minor
    "$BREW_BASH" "$PLAN_INDEX" complete 4 \
        "https://github.com/test/repo/releases/tag/0.4.0"
    local row; row=$(grep "\[4\](Plan4.md)" "$FIXTURE_ROOT/plans/INDEX.md")
    [[ "$row" == *"| 0.4.0 |"* ]]
    [[ "$row" != *"pending"* ]]
}

@test "complete: exits 1 when plan not in index" {
    "$BREW_BASH" "$PLAN_INDEX" init
    run "$BREW_BASH" "$PLAN_INDEX" complete 99 "https://example.com/tag/0.99.0"
    [ "$status" -eq 1 ]
}

# ---------------------------------------------------------------------------
# check — row-driven: each row's Version must match its own recorded tag URL
# (no git tags, no tag_to_plan_id — Plan 3.2, D1)
# ---------------------------------------------------------------------------

@test "check: exits 0 when there are no tagged rows" {
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 4 "Pending" --release minor   # no tag URL yet
    run "$BREW_BASH" "$PLAN_INDEX" check
    [ "$status" -eq 0 ]
}

@test "check: exits 0 when a completed row matches its tag URL" {
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 4 "Latest" --release minor
    "$BREW_BASH" "$PLAN_INDEX" complete 4 \
        "https://github.com/test/testrepo/releases/tag/0.4.0"
    run "$BREW_BASH" "$PLAN_INDEX" check
    [ "$status" -eq 0 ]
}

@test "check: does not consult git tags (a stray tag is ignored)" {
    add_plan_final_commit 9 90 "9.9.9"   # a git tag with no matching row
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 4 "Latest" --release minor
    "$BREW_BASH" "$PLAN_INDEX" complete 4 \
        "https://github.com/test/testrepo/releases/tag/0.4.0"
    run "$BREW_BASH" "$PLAN_INDEX" check
    [ "$status" -eq 0 ]
}

@test "check: exits 1 when a row's Version disagrees with its tag URL" {
    "$BREW_BASH" "$PLAN_INDEX" init
    # Hand-seed a row whose Version cell (0.3.0) contradicts its tag URL (0.4.0).
    seed_index <<'INDEX'
# Test Index

| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [4](Plan4.md) | Drifted | 0.3.0 | complete | [0.4.0](https://github.com/test/testrepo/releases/tag/0.4.0) |
INDEX
    run "$BREW_BASH" "$PLAN_INDEX" check
    [ "$status" -eq 1 ]
    [[ "$output" == *"4"* ]]
}

@test "check: exits 1 when a tagged row is still in-progress" {
    "$BREW_BASH" "$PLAN_INDEX" init
    seed_index <<'INDEX'
# Test Index

| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [4](Plan4.md) | Stale | 0.4.0 | in-progress | [0.4.0](https://github.com/test/testrepo/releases/tag/0.4.0) |
INDEX
    run "$BREW_BASH" "$PLAN_INDEX" check
    [ "$status" -eq 1 ]
    [[ "$output" == *"4"* ]]
}

@test "check: --dry-run alias behaves identically to check" {
    "$BREW_BASH" "$PLAN_INDEX" init
    seed_index <<'INDEX'
# Test Index

| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [4](Plan4.md) | Stale | 0.4.0 | in-progress | [0.4.0](https://github.com/test/testrepo/releases/tag/0.4.0) |
INDEX
    run "$BREW_BASH" "$PLAN_INDEX" check
    local check_status="$status"
    run "$BREW_BASH" "$PLAN_INDEX" repair --dry-run
    [ "$status" -eq "$check_status" ]
}

# ---------------------------------------------------------------------------
# repair
# ---------------------------------------------------------------------------

@test "repair: exits 0 when index is already clean" {
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 4 "Latest" --release minor
    "$BREW_BASH" "$PLAN_INDEX" complete 4 \
        "https://github.com/test/testrepo/releases/tag/0.4.0"
    run "$BREW_BASH" "$PLAN_INDEX" repair
    [ "$status" -eq 0 ]
}

@test "repair: marks a tagged in-progress row complete from its own tag URL" {
    "$BREW_BASH" "$PLAN_INDEX" init
    seed_index <<'INDEX'
# Test Index

| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [4](Plan4.md) | Stale | 0.4.0 | in-progress | [0.4.0](https://github.com/test/testrepo/releases/tag/0.4.0) |
INDEX
    "$BREW_BASH" "$PLAN_INDEX" repair
    grep -q "| \[4\].*| complete |" "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "repair: rewrites a drifted Version from its own tag URL" {
    "$BREW_BASH" "$PLAN_INDEX" init
    seed_index <<'INDEX'
# Test Index

| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [4](Plan4.md) | Drifted | 0.3.0 | complete | [0.4.0](https://github.com/test/testrepo/releases/tag/0.4.0) |
INDEX
    "$BREW_BASH" "$PLAN_INDEX" repair
    local row; row=$(grep "\[4\](Plan4.md)" "$FIXTURE_ROOT/plans/INDEX.md")
    [[ "$row" == *"| 0.4.0 |"* ]]
    [[ "$row" != *"| 0.3.0 |"* ]]
}

@test "repair --dry-run: does not modify file" {
    "$BREW_BASH" "$PLAN_INDEX" init
    seed_index <<'INDEX'
# Test Index

| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [4](Plan4.md) | Stale | 0.4.0 | in-progress | [0.4.0](https://github.com/test/testrepo/releases/tag/0.4.0) |
INDEX
    local before; before=$(cat "$FIXTURE_ROOT/plans/INDEX.md")

    run "$BREW_BASH" "$PLAN_INDEX" repair --dry-run
    [ "$status" -eq 1 ]

    local after; after=$(cat "$FIXTURE_ROOT/plans/INDEX.md")
    [ "$before" = "$after" ]
}

@test "repair: unknown command exits 1" {
    run "$BREW_BASH" "$PLAN_INDEX" foobar
    [ "$status" -eq 1 ]
}

# ---------------------------------------------------------------------------
# Completeness gate + set-row under real git-bug ignition
# (Plan 2026-07-30-land-path-hardening, Phase 1, D1). gitbug_is_source() is now
# true ONLY when the store is WHOLE — the kind:plan bug count equals the on-disk
# plans/*.md count (excluding INDEX.md). A PARTIAL store (fewer bugs than files —
# a mid-migration or fresh clone) falls through to the additive file-append, so
# it never triggers the plan-project.sh whole-file regen that dropped 28 file-only
# rows during 0.3.10 (bug 8b0f94a; the recurrence is 327a9c3). `set-row` is still
# reachable even under a WHOLE store (deliberately absent from the regen
# short-circuit), so the land path fills one row without a regen. These cases
# build a REAL git-bug store rather than the file-fallback setup_fixture.
# ---------------------------------------------------------------------------

_gitbug_available() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# setup_store_fixture <n_file_only> — a hermetic repo with a configured git-bug
# user, ONE kind:plan bug (IGNITED_SLUG) PLUS its on-disk plan .md file, the
# shared store-lock lib, and plan-project.sh copied in so the projected-row
# comparison works. Creates <n_file_only> EXTRA plan .md files with NO backing
# bug, which sets the completeness relationship:
#   n_file_only=0 → file_n == store_n == 1 → WHOLE   store → gitbug_is_source true
#   n_file_only>0 → file_n  >  store_n     → PARTIAL store → file-append fallback
# Seeds INDEX with a file-only row plus the fixture plan's pending row so the
# no-drop assertion has a file-only row to protect. Exports IGNITED_SLUG/IGNITED_ID.
setup_store_fixture() {
    local n_file_only="${1:-0}"
    IGNITED_ROOT="$(mktemp -d)"
    _IGN_OLD_PWD="$PWD"
    _IGN_OLD_PROJECT_ROOT="${PROJECT_ROOT:-}"
    # Projector libs honour PROJECT_ROOT under bats; point them at this fixture.
    export PROJECT_ROOT="$IGNITED_ROOT"
    local real_git
    real_git="$(command -v git)"
    (
        cd "$IGNITED_ROOT" || exit 1
        "$real_git" init -q
        "$real_git" config user.email t@t.local
        "$real_git" config user.name "Test Suite"
        "$real_git" config commit.gpgsign false
        "$real_git" commit -q --allow-empty -m init
        git bug user new --non-interactive --email t@t.local --name "Test Suite" >/dev/null 2>&1
    )
    mkdir -p "$IGNITED_ROOT/plans" "$IGNITED_ROOT/.claude/scripts/lib"
    # plan-index.sh sources the store lock and, under a whole store, delegates
    # regen to plan-project.sh; copy the projector and every sibling it sources.
    cp "$_REPO_ROOT/.claude/scripts/lib/"*.sh \
        "$IGNITED_ROOT/.claude/scripts/lib/"
    cp "$_REPO_ROOT/.claude/scripts/plan-project.sh" \
        "$IGNITED_ROOT/.claude/scripts/plan-project.sh"
    cp "$_REPO_ROOT/.claude/scripts/plan-bug-enumerate.sh" \
        "$IGNITED_ROOT/.claude/scripts/plan-bug-enumerate.sh"
    cp "$_REPO_ROOT/.claude/scripts/plan-labels.sh" \
        "$IGNITED_ROOT/.claude/scripts/plan-labels.sh"
    local planbug="$_REPO_ROOT/.claude/scripts/plan-bug.sh"

    IGNITED_SLUG="2026-07-28-a-fixture-plan"
    export PROJECT_ROOT="$IGNITED_ROOT"
    cd "$IGNITED_ROOT" || return 1
    IGNITED_ID="$("$BREW_BASH" "$planbug" new --slug "$IGNITED_SLUG" --title "A fixture plan" \
        --type tooling --release patch --body "overview")"
    # The bug's own on-disk plan file — counted by _count_plan_files (store_n=1).
    printf '# A fixture plan\n' >"$IGNITED_ROOT/plans/${IGNITED_SLUG}.md"

    # Extra file-only plan files (no backing bug) push file_n above store_n,
    # making the store PARTIAL. n_file_only=0 leaves a WHOLE store.
    local i
    for ((i = 0; i < n_file_only; i++)); do
        printf '# File only %s\n' "$i" >"$IGNITED_ROOT/plans/2026-07-09-fileonly${i}.md"
    done

    cat >"$IGNITED_ROOT/plans/INDEX.md" <<EOF
# InductiveKeyPath — Plans Index

| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [2026-07-09-fileonly0](2026-07-09-fileonly0.md) | File Only Plan | 0.1.0 | complete | [0.1.0](https://github.com/rvsrvs/InductiveKeyPaths/releases/tag/0.1.0) |
| [${IGNITED_SLUG}](${IGNITED_SLUG}.md) | A fixture plan | — (pending) | in-progress | — |
EOF
}

teardown_ignited_fixture() {
    cd "$_IGN_OLD_PWD" || return 1
    rm -rf "$IGNITED_ROOT"
    PROJECT_ROOT="$_IGN_OLD_PROJECT_ROOT"
    unset IGNITED_ROOT _IGN_OLD_PWD _IGN_OLD_PROJECT_ROOT IGNITED_SLUG IGNITED_ID
}

@test "set-row: missing args exits 1" {
    "$BREW_BASH" "$PLAN_INDEX" init
    run "$BREW_BASH" "$PLAN_INDEX" set-row
    [ "$status" -eq 1 ]
    run "$BREW_BASH" "$PLAN_INDEX" set-row 3
    [ "$status" -eq 1 ]
}

@test "set-row: additive edit fills exactly the target row (file fallback)" {
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 3 "Keep Me" "0.3.0"
    "$BREW_BASH" "$PLAN_INDEX" add 4 "Fill Me" --release minor
    "$BREW_BASH" "$PLAN_INDEX" set-row 4 \
        "https://github.com/test/testrepo/releases/tag/0.4.0"
    # target row filled
    local row; row=$(grep "\[4\](Plan4.md)" "$FIXTURE_ROOT/plans/INDEX.md")
    [[ "$row" == *"| 0.4.0 |"* ]]
    [[ "$row" == *"| complete |"* ]]
    # the other row is byte-untouched
    grep -q "| \[3\](Plan3.md) | Keep Me | 0.3.0 | in-progress | — |" \
        "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "set-row: under a whole store, the additive edit fills the row and matches the projection" {
    _gitbug_available || skip "git-bug not installed"
    setup_store_fixture 0 # WHOLE store → gitbug_is_source true

    # Sanity: with a whole store, `add` short-circuits to a whole-file regen.
    run "$BREW_BASH" "$PLAN_INDEX" add zzz "Z" --release patch
    [ "$status" -eq 0 ]
    [[ "$output" == *"regenerated"* ]]

    # Restore the seeded INDEX (the regen above rewrote it from the store).
    cat >"$IGNITED_ROOT/plans/INDEX.md" <<EOF
# InductiveKeyPath — Plans Index

| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [${IGNITED_SLUG}](${IGNITED_SLUG}.md) | A fixture plan | — (pending) | in-progress | — |
EOF

    # `set-row` is deliberately absent from the regen short-circuit, so it does an
    # additive single-row edit even under a whole store (the land path uses this).
    run "$BREW_BASH" "$PLAN_INDEX" set-row "$IGNITED_SLUG" \
        "https://github.com/rvsrvs/InductiveKeyPaths/releases/tag/0.3.9"
    [ "$status" -eq 0 ]

    # The additive row is byte-identical to the projection once the plan lands.
    local additive_row
    additive_row=$(grep -F "$IGNITED_SLUG" "$IGNITED_ROOT/plans/INDEX.md")
    git bug bug label new "$IGNITED_ID" "landed:0.3.9" >/dev/null
    local projected_row
    projected_row=$("$BREW_BASH" "$_REPO_ROOT/.claude/scripts/plan-project.sh" index --stdout |
        grep -F "$IGNITED_SLUG")

    teardown_ignited_fixture
    [ "$additive_row" = "$projected_row" ]
}

# ---------------------------------------------------------------------------
# gitbug_is_source completeness gate (Plan 2026-07-30-land-path-hardening, Phase
# 1, D1) — whole / partial / empty / malformed store. A partial store must never
# regenerate the whole INDEX (bug 327a9c3; recurrence of the 0.3.10 wipe 8b0f94a).
# ---------------------------------------------------------------------------

@test "gate: whole store (bugs == plan files) → gitbug is INDEX source, add regenerates" {
    _gitbug_available || skip "git-bug not installed"
    setup_store_fixture 0
    run "$BREW_BASH" "$PLAN_INDEX" add 2026-08-09-zzz "Z" --release patch
    [ "$status" -eq 0 ]
    [[ "$output" == *"regenerated"* ]]
    # Whole-store projection banner (not hybrid).
    grep -qF "do not edit by hand" "$IGNITED_ROOT/plans/INDEX.md"
    ! grep -qF "Hybrid INDEX ledger" "$IGNITED_ROOT/plans/INDEX.md"
    teardown_ignited_fixture
}

@test "gate: partial store (fewer bugs than files) → add file-appends, file-only row preserved (327a9c3)" {
    _gitbug_available || skip "git-bug not installed"
    setup_store_fixture 1 # 2 plan files, 1 bug → PARTIAL
    run "$BREW_BASH" "$PLAN_INDEX" add 2026-08-09-zzz "Z" --release patch
    [ "$status" -eq 0 ]
    [[ "$output" == *"Added"* ]]
    [[ "$output" != *"regenerated"* ]]
    # the file-only row must survive (no whole-file regen wipe)
    grep -q "| \[2026-07-09-fileonly0\](2026-07-09-fileonly0.md) | File Only Plan | 0.1.0 | complete |" \
        "$IGNITED_ROOT/plans/INDEX.md"
    # the fixture row survives and the new row was appended
    grep -qF "[${IGNITED_SLUG}](${IGNITED_SLUG}.md)" "$IGNITED_ROOT/plans/INDEX.md"
    grep -qF "[2026-08-09-zzz](2026-08-09-zzz.md)" "$IGNITED_ROOT/plans/INDEX.md"
    teardown_ignited_fixture
}

@test "gate: partial store emits a store-vs-file drift notice (OQ2, no silent caps)" {
    _gitbug_available || skip "git-bug not installed"
    setup_store_fixture 1
    run "$BREW_BASH" "$PLAN_INDEX" add 2026-08-09-zzz "Z" --release patch
    [ "$status" -eq 0 ]
    [[ "$output" == *"partial kind:plan store"* ]]
    teardown_ignited_fixture
}

@test "gate: empty store (no kind:plan bugs) with plan files present → file-append, no regen" {
    "$BREW_BASH" "$PLAN_INDEX" init
    "$BREW_BASH" "$PLAN_INDEX" add 2026-07-09-fileonly0 "File Only" --release patch
    printf '# f\n' >"$FIXTURE_ROOT/plans/2026-07-09-fileonly0.md"
    run "$BREW_BASH" "$PLAN_INDEX" add 2026-08-01-new "New" --release patch
    [ "$status" -eq 0 ]
    [[ "$output" == *"Added"* ]]
    [[ "$output" != *"regenerated"* ]]
    grep -qF "2026-07-09-fileonly0.md" "$FIXTURE_ROOT/plans/INDEX.md"
    grep -qF "2026-08-01-new.md" "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "gate: malformed store count (non-numeric) → fail-safe file-append, no regen" {
    _gitbug_available || skip "git-bug not installed"
    setup_store_fixture 0 # whole store: without the stub, add would regen
    # Shadow jq with a stub that emits a non-numeric count. The regex fail-safe in
    # gitbug_is_source must treat an unparseable count as "not source" → file-append.
    local stubdir="$IGNITED_ROOT/stub"
    mkdir -p "$stubdir"
    cat >"$stubdir/jq" <<'JQ'
#!/opt/homebrew/bin/bash
cat >/dev/null
echo "not-a-number"
JQ
    chmod +x "$stubdir/jq"
    local oldpath="$PATH"
    PATH="$stubdir:$PATH"
    run "$BREW_BASH" "$PLAN_INDEX" add 2026-08-09-zzz "Z" --release patch
    PATH="$oldpath"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Added"* ]]
    [[ "$output" != *"regenerated"* ]]
    teardown_ignited_fixture
}

# ---------------------------------------------------------------------------
# Schedulable-only completeness denominator (Plan
# 2026-07-30-index-master-only-land-fill Phase 1, D3 / bug 081caaf). Non-date-slug
# basenames under plans/ (design drafts, residual Dewey PlanN.md, etc.) must not
# inflate file_n and block whole-store ignition.
# ---------------------------------------------------------------------------

@test "gate: non-schedulable design draft does not inflate file count (081caaf)" {
    _gitbug_available || skip "git-bug not installed"
    setup_store_fixture 0 # 1 bug + 1 date-slug file → WHOLE without the draft
    # Design / draft basenames that fail DATE_SLUG_RE — must not make store partial.
    printf '# design draft\n' >"$IGNITED_ROOT/plans/wiki-federation-split-design.md"
    printf '# residual Dewey\n' >"$IGNITED_ROOT/plans/Plan99.md"
    printf '# uppercase draft\n' >"$IGNITED_ROOT/plans/PlanBorrowedWitnessUpgrades-DRAFT.md"
    run "$BREW_BASH" "$PLAN_INDEX" add 2026-08-09-zzz "Z" --release patch
    [ "$status" -eq 0 ]
    # Still whole: kind:plan count matches schedulable-only file count.
    [[ "$output" == *"regenerated"* ]]
    [[ "$output" != *"partial kind:plan store"* ]]
    teardown_ignited_fixture
}

@test "gate: real date-slug file is included in the completeness denominator" {
    _gitbug_available || skip "git-bug not installed"
    setup_store_fixture 0 # WHOLE
    # An extra *schedulable* slug with no bug → PARTIAL (file_n becomes 2).
    printf '# extra slug\n' >"$IGNITED_ROOT/plans/2026-08-01-extra-schedulable.md"
    run "$BREW_BASH" "$PLAN_INDEX" add 2026-08-09-zzz "Z" --release patch
    [ "$status" -eq 0 ]
    [[ "$output" == *"partial kind:plan store"* ]]
    [[ "$output" == *"Added"* ]]
    [[ "$output" != *"regenerated"* ]]
    teardown_ignited_fixture
}

# ---------------------------------------------------------------------------
# merge-resolve (Plan 2026-07-30-index-master-only-land-fill Phase 5 / f948e53)
# ---------------------------------------------------------------------------

@test "merge-resolve: unions rows from two sides without dropping either" {
    local ours theirs out
    ours="$FIXTURE_ROOT/ours.md"
    theirs="$FIXTURE_ROOT/theirs.md"
    out="$FIXTURE_ROOT/out.md"
    cat >"$ours" <<'MD'
# Index

| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [2026-07-01-alpha](2026-07-01-alpha.md) | Alpha | 0.1.0 | complete | [0.1.0](https://example/tag/0.1.0) |
| [2026-07-10-only-ours](2026-07-10-only-ours.md) | Only Ours | — (pending) | in-progress | — |
MD
    cat >"$theirs" <<'MD'
# Index

| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [2026-07-01-alpha](2026-07-01-alpha.md) | Alpha | 0.1.0 | complete | [0.1.0](https://example/tag/0.1.0) |
| [2026-07-20-only-theirs](2026-07-20-only-theirs.md) | Only Theirs | 0.2.0 | complete | [0.2.0](https://example/tag/0.2.0) |
MD
    run "$BREW_BASH" "$PLAN_INDEX" merge-resolve --ours "$ours" --theirs "$theirs" --out "$out"
    [ "$status" -eq 0 ]
    grep -qF "2026-07-01-alpha" "$out"
    grep -qF "2026-07-10-only-ours" "$out"
    grep -qF "2026-07-20-only-theirs" "$out"
    [[ "$(grep -c '^| \[' "$out")" -eq 3 ]]
}

@test "merge-resolve: same slug prefers complete+semver over pending" {
    local ours theirs out
    ours="$FIXTURE_ROOT/ours.md"
    theirs="$FIXTURE_ROOT/theirs.md"
    out="$FIXTURE_ROOT/out.md"
    cat >"$ours" <<'MD'
| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [2026-07-15-shared](2026-07-15-shared.md) | Shared | — (pending) | in-progress | — |
MD
    cat >"$theirs" <<'MD'
| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [2026-07-15-shared](2026-07-15-shared.md) | Shared | 0.3.9 | complete | [0.3.9](https://example/tag/0.3.9) |
MD
    run "$BREW_BASH" "$PLAN_INDEX" merge-resolve --ours "$ours" --theirs "$theirs" --out "$out"
    [ "$status" -eq 0 ]
    row="$(grep -F "2026-07-15-shared" "$out")"
    [[ "$row" == *"0.3.9"* ]]
    [[ "$row" == *"complete"* ]]
    [[ "$row" != *"pending"* ]]
}

@test "merge-resolve: never regenerates from gitbug (file path only)" {
    _gitbug_available || skip "git-bug not installed"
    setup_store_fixture 0
    local ours theirs out
    ours="$IGNITED_ROOT/ours.md"
    theirs="$IGNITED_ROOT/theirs.md"
    out="$IGNITED_ROOT/out.md"
    cat >"$ours" <<MD
| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [${IGNITED_SLUG}](${IGNITED_SLUG}.md) | A fixture plan | — (pending) | in-progress | — |
| [2026-07-09-fileonly0](2026-07-09-fileonly0.md) | File Only | 0.1.0 | complete | [0.1.0](https://example/tag/0.1.0) |
MD
    cat >"$theirs" <<MD
| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [${IGNITED_SLUG}](${IGNITED_SLUG}.md) | A fixture plan | 0.3.9 | complete | [0.3.9](https://example/tag/0.3.9) |
MD
    run "$BREW_BASH" "$PLAN_INDEX" merge-resolve --ours "$ours" --theirs "$theirs" --out "$out"
    [ "$status" -eq 0 ]
    [[ "$output" != *"regenerated"* ]]
    grep -qF "2026-07-09-fileonly0" "$out"
    grep -qF "0.3.9" "$out"
    teardown_ignited_fixture
}
