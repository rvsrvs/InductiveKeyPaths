#!/usr/bin/env bats
# Tests for plan-archive/scripts/plan-index.sh
load 'lib/test-utils.bash'

setup()    { setup_fixture; }
teardown() { teardown_fixture; }

# ---------------------------------------------------------------------------
# init
# ---------------------------------------------------------------------------

@test "init: creates plans/INDEX.md" {
    rm -f "$FIXTURE_ROOT/plans/INDEX.md"
    run bash "$PLAN_INDEX" init
    [ "$status" -eq 0 ]
    [ -f "$FIXTURE_ROOT/plans/INDEX.md" ]
}

@test "init: created file has header row" {
    bash "$PLAN_INDEX" init
    grep -q "| Plan | Title |" "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "init: idempotent — second call does not corrupt" {
    bash "$PLAN_INDEX" init
    local before; before=$(cat "$FIXTURE_ROOT/plans/INDEX.md")
    bash "$PLAN_INDEX" init
    local after; after=$(cat "$FIXTURE_ROOT/plans/INDEX.md")
    [ "$before" = "$after" ]
}

@test "init: creates plans/ directory if missing" {
    rm -rf "$FIXTURE_ROOT/plans"
    run bash "$PLAN_INDEX" init
    [ "$status" -eq 0 ]
    [ -d "$FIXTURE_ROOT/plans" ]
}

# ---------------------------------------------------------------------------
# add — basic insertion
# ---------------------------------------------------------------------------

@test "add: exit 0" {
    bash "$PLAN_INDEX" init
    run bash "$PLAN_INDEX" add 3 "Title" "0.3.0"
    [ "$status" -eq 0 ]
}

@test "add: row appears in INDEX.md" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 3 "Title" "0.3.0"
    grep -q "\[3\](Plan3.md)" "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "add: status is in-progress" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 3 "Title" "0.3.0"
    grep -q "in-progress" "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "add: row has 5 columns" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 3 "Title" "0.3.0"
    local row; row=$(grep "\[3\](Plan3.md)" "$FIXTURE_ROOT/plans/INDEX.md")
    # Count pipes: a 5-column row has 6 pipes
    local pipes; pipes=$(echo "$row" | tr -cd '|' | wc -c | tr -d ' ')
    [ "$pipes" -eq 6 ]
}

# ---------------------------------------------------------------------------
# add — release kind (preferred form) + back-compat
# ---------------------------------------------------------------------------

@test "add --release: records a pending version (kind not stored in INDEX)" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 4 "Title" --release minor
    local row; row=$(grep "\[4\](Plan4.md)" "$FIXTURE_ROOT/plans/INDEX.md")
    [[ "$row" == *"— (pending)"* ]]
    [[ "$row" == *"in-progress"* ]]
    # The release kind lives in the plan file header, not INDEX — no kind cell.
    [[ "$row" != *"| minor |"* ]]
}

@test "add --release: each kind is accepted (pending row inserted)" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 4 "Maj" --release major
    bash "$PLAN_INDEX" add 5 "Pat" --release patch
    grep -q "\[4\](Plan4.md).*— (pending).*in-progress" "$FIXTURE_ROOT/plans/INDEX.md"
    grep -q "\[5\](Plan5.md).*— (pending).*in-progress" "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "add --release: invalid kind exits 1" {
    bash "$PLAN_INDEX" init
    run bash "$PLAN_INDEX" add 4 "Title" --release huge
    [ "$status" -eq 1 ]
}

@test "add: back-compat literal version" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 3 "Title" "0.3.0"
    local row; row=$(grep "\[3\](Plan3.md)" "$FIXTURE_ROOT/plans/INDEX.md")
    [[ "$row" == *"| 0.3.0 |"* ]]
    [[ "$row" == *"in-progress"* ]]
}

@test "add: missing version and release exits 1" {
    bash "$PLAN_INDEX" init
    run bash "$PLAN_INDEX" add 3 "Title"
    [ "$status" -eq 1 ]
}

@test "add: idempotent — duplicate add is silent no-op" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 3 "Title" "0.3.0"
    local before; before=$(cat "$FIXTURE_ROOT/plans/INDEX.md")
    run bash "$PLAN_INDEX" add 3 "Different Title" "0.3.0"
    [ "$status" -eq 0 ]
    local after; after=$(cat "$FIXTURE_ROOT/plans/INDEX.md")
    [ "$before" = "$after" ]
}

# ---------------------------------------------------------------------------
# add — Dewey-decimal ordering
# ---------------------------------------------------------------------------

@test "add: 2 < 3 (integer order)" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 3 "Three" "0.3.0"
    bash "$PLAN_INDEX" add 2 "Two"   "0.2.0"
    local lines; lines=$(grep -n "Plan" "$FIXTURE_ROOT/plans/INDEX.md")
    local line2; line2=$(echo "$lines" | grep "\[2\]" | cut -d: -f1)
    local line3; line3=$(echo "$lines" | grep "\[3\]" | cut -d: -f1)
    [ "$line2" -lt "$line3" ]
}

@test "add: 2.1 < 2.2 < 3 (decimal sub-plan order)" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 3   "Three"      "0.3.0"
    bash "$PLAN_INDEX" add 2.2 "Two-Two"    "0.2.2"
    bash "$PLAN_INDEX" add 2.1 "Two-One"    "0.2.1"
    local out; out=$(grep -n "Plan[0-9]" "$FIXTURE_ROOT/plans/INDEX.md")
    local l21; l21=$(echo "$out" | grep "\[2.1\]" | cut -d: -f1)
    local l22; l22=$(echo "$out" | grep "\[2.2\]" | cut -d: -f1)
    local l3;  l3=$(echo  "$out" | grep "\[3\]"   | cut -d: -f1)
    [ "$l21" -lt "$l22" ]
    [ "$l22" -lt "$l3"  ]
}

@test "add: 4a < 4b (letter suffix order)" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 4b "Four-B" "0.4.2"
    bash "$PLAN_INDEX" add 4a "Four-A" "0.4.1"
    local out; out=$(grep -n "Plan4" "$FIXTURE_ROOT/plans/INDEX.md")
    local la; la=$(echo "$out" | grep "\[4a\]" | cut -d: -f1)
    local lb; lb=$(echo "$out" | grep "\[4b\]" | cut -d: -f1)
    [ "$la" -lt "$lb" ]
}

@test "add: 2.5 < 2.6 < 2.51 (numeric component comparison)" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 2.51 "Two-51" "0.2.51"
    bash "$PLAN_INDEX" add 2.6  "Two-6"  "0.2.6"
    bash "$PLAN_INDEX" add 2.5  "Two-5"  "0.2.5"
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
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 2026-07-27-affine-traversal "Affine Traversal" --release patch
    grep -qF "[2026-07-27-affine-traversal](2026-07-27-affine-traversal.md)" \
        "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "add: date-slug row records a pending version (kind not stored in INDEX)" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 2026-07-27-affine-traversal "Affine Traversal" --release patch
    local row; row=$(grep -F "2026-07-27-affine-traversal.md" "$FIXTURE_ROOT/plans/INDEX.md")
    [[ "$row" == *"— (pending)"* ]]
    [[ "$row" == *"in-progress"* ]]
    [[ "$row" != *"| patch |"* ]]
}

@test "add: duplicate date-slug is a silent no-op" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 2026-07-27-affine-traversal "Affine" --release patch
    local before; before=$(cat "$FIXTURE_ROOT/plans/INDEX.md")
    run bash "$PLAN_INDEX" add 2026-07-27-affine-traversal "Other" --release patch
    [ "$status" -eq 0 ]
    local after; after=$(cat "$FIXTURE_ROOT/plans/INDEX.md")
    [ "$before" = "$after" ]
}

@test "add: two date-slugs order chronologically" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 2026-08-01-later   "Later"   --release patch
    bash "$PLAN_INDEX" add 2026-07-27-earlier "Earlier" --release patch
    local out; out=$(grep -n "\.md)" "$FIXTURE_ROOT/plans/INDEX.md")
    local le; le=$(echo "$out" | grep "2026-07-27-earlier" | cut -d: -f1)
    local ll; ll=$(echo "$out" | grep "2026-08-01-later"   | cut -d: -f1)
    [ "$le" -lt "$ll" ]
}

@test "add: mixed-form — date-slugs precede residual Dewey (OQ2)" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 3.8 "Dewey Boundary" --release patch
    bash "$PLAN_INDEX" add 2026-07-27-affine "Affine" --release patch
    local out; out=$(grep -n "\.md)" "$FIXTURE_ROOT/plans/INDEX.md")
    local lslug; lslug=$(echo "$out" | grep "2026-07-27-affine" | cut -d: -f1)
    local ldewey; ldewey=$(echo "$out" | grep "\[3.8\](Plan3.8.md)" | cut -d: -f1)
    [ "$lslug" -lt "$ldewey" ]
}

# ---------------------------------------------------------------------------
# complete
# ---------------------------------------------------------------------------

@test "complete: status changes to 'complete'" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 3 "Title" "0.3.0"
    bash "$PLAN_INDEX" complete 3 \
        "https://github.com/test/repo/releases/tag/0.3.0"
    grep -q "| \[3\].*| complete |" "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "complete: tag link uses basename of tag_url as label" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 3 "Title" "0.3.0"
    bash "$PLAN_INDEX" complete 3 \
        "https://github.com/test/repo/releases/tag/0.3.0"
    grep -q "\[0.3.0\](https://github.com/test/repo/releases/tag/0.3.0)" \
        "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "complete: fills Version column from the tag URL basename" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 4 "Title" --release minor
    bash "$PLAN_INDEX" complete 4 \
        "https://github.com/test/repo/releases/tag/0.4.0"
    local row; row=$(grep "\[4\](Plan4.md)" "$FIXTURE_ROOT/plans/INDEX.md")
    [[ "$row" == *"| 0.4.0 |"* ]]
    [[ "$row" != *"pending"* ]]
}

@test "complete: exits 1 when plan not in index" {
    bash "$PLAN_INDEX" init
    run bash "$PLAN_INDEX" complete 99 "https://example.com/tag/0.99.0"
    [ "$status" -eq 1 ]
}

# ---------------------------------------------------------------------------
# check — row-driven: each row's Version must match its own recorded tag URL
# (no git tags, no tag_to_plan_id — Plan 3.2, D1)
# ---------------------------------------------------------------------------

@test "check: exits 0 when there are no tagged rows" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 4 "Pending" --release minor   # no tag URL yet
    run bash "$PLAN_INDEX" check
    [ "$status" -eq 0 ]
}

@test "check: exits 0 when a completed row matches its tag URL" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 4 "Latest" --release minor
    bash "$PLAN_INDEX" complete 4 \
        "https://github.com/test/testrepo/releases/tag/0.4.0"
    run bash "$PLAN_INDEX" check
    [ "$status" -eq 0 ]
}

@test "check: does not consult git tags (a stray tag is ignored)" {
    add_plan_final_commit 9 90 "9.9.9"   # a git tag with no matching row
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 4 "Latest" --release minor
    bash "$PLAN_INDEX" complete 4 \
        "https://github.com/test/testrepo/releases/tag/0.4.0"
    run bash "$PLAN_INDEX" check
    [ "$status" -eq 0 ]
}

@test "check: exits 1 when a row's Version disagrees with its tag URL" {
    bash "$PLAN_INDEX" init
    # Hand-seed a row whose Version cell (0.3.0) contradicts its tag URL (0.4.0).
    seed_index <<'INDEX'
# Test Index

| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [4](Plan4.md) | Drifted | 0.3.0 | complete | [0.4.0](https://github.com/test/testrepo/releases/tag/0.4.0) |
INDEX
    run bash "$PLAN_INDEX" check
    [ "$status" -eq 1 ]
    [[ "$output" == *"4"* ]]
}

@test "check: exits 1 when a tagged row is still in-progress" {
    bash "$PLAN_INDEX" init
    seed_index <<'INDEX'
# Test Index

| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [4](Plan4.md) | Stale | 0.4.0 | in-progress | [0.4.0](https://github.com/test/testrepo/releases/tag/0.4.0) |
INDEX
    run bash "$PLAN_INDEX" check
    [ "$status" -eq 1 ]
    [[ "$output" == *"4"* ]]
}

@test "check: --dry-run alias behaves identically to check" {
    bash "$PLAN_INDEX" init
    seed_index <<'INDEX'
# Test Index

| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [4](Plan4.md) | Stale | 0.4.0 | in-progress | [0.4.0](https://github.com/test/testrepo/releases/tag/0.4.0) |
INDEX
    run bash "$PLAN_INDEX" check
    local check_status="$status"
    run bash "$PLAN_INDEX" repair --dry-run
    [ "$status" -eq "$check_status" ]
}

# ---------------------------------------------------------------------------
# repair
# ---------------------------------------------------------------------------

@test "repair: exits 0 when index is already clean" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 4 "Latest" --release minor
    bash "$PLAN_INDEX" complete 4 \
        "https://github.com/test/testrepo/releases/tag/0.4.0"
    run bash "$PLAN_INDEX" repair
    [ "$status" -eq 0 ]
}

@test "repair: marks a tagged in-progress row complete from its own tag URL" {
    bash "$PLAN_INDEX" init
    seed_index <<'INDEX'
# Test Index

| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [4](Plan4.md) | Stale | 0.4.0 | in-progress | [0.4.0](https://github.com/test/testrepo/releases/tag/0.4.0) |
INDEX
    bash "$PLAN_INDEX" repair
    grep -q "| \[4\].*| complete |" "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "repair: rewrites a drifted Version from its own tag URL" {
    bash "$PLAN_INDEX" init
    seed_index <<'INDEX'
# Test Index

| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [4](Plan4.md) | Drifted | 0.3.0 | complete | [0.4.0](https://github.com/test/testrepo/releases/tag/0.4.0) |
INDEX
    bash "$PLAN_INDEX" repair
    local row; row=$(grep "\[4\](Plan4.md)" "$FIXTURE_ROOT/plans/INDEX.md")
    [[ "$row" == *"| 0.4.0 |"* ]]
    [[ "$row" != *"| 0.3.0 |"* ]]
}

@test "repair --dry-run: does not modify file" {
    bash "$PLAN_INDEX" init
    seed_index <<'INDEX'
# Test Index

| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [4](Plan4.md) | Stale | 0.4.0 | in-progress | [0.4.0](https://github.com/test/testrepo/releases/tag/0.4.0) |
INDEX
    local before; before=$(cat "$FIXTURE_ROOT/plans/INDEX.md")

    run bash "$PLAN_INDEX" repair --dry-run
    [ "$status" -eq 1 ]

    local after; after=$(cat "$FIXTURE_ROOT/plans/INDEX.md")
    [ "$before" = "$after" ]
}

@test "repair: unknown command exits 1" {
    run bash "$PLAN_INDEX" foobar
    [ "$status" -eq 1 ]
}

# ---------------------------------------------------------------------------
# set-row — additive single-row edit under partial gitbug ignition
# (Plan 2026-07-29-verified-git-bug-store-migration-and-mechanical-land, Phase 2,
# D4). Unlike `add`/`complete`, `set-row` is reachable when gitbug_is_source() is
# true: it is deliberately absent from the whole-file regen short-circuit, so a
# 2-of-N store never triggers the plan-project.sh regen that dropped 28 file-only
# rows during 0.3.10 (bug 8b0f94a). These cases build a REAL git-bug store (one
# kind:plan bug ⇒ ignition active) rather than the file-fallback setup_fixture.
# ---------------------------------------------------------------------------

_gitbug_available() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# setup_ignited_fixture — a hermetic repo with a configured git-bug user, ONE
# kind:plan bug (so gitbug_is_source() is true), the shared store-lock lib, and
# plan-project.sh + its deps copied in so the projected-row comparison works.
# Seeds an INDEX with a file-only row plus the fixture plan's pending row, so the
# no-drop assertion has a file-only row to protect. Exports IGNITED_SLUG /
# IGNITED_ID.
setup_ignited_fixture() {
    IGNITED_ROOT="$(mktemp -d)"
    _IGN_OLD_PWD="$PWD"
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
    # plan-index.sh sources the store lock and, under ignition, delegates regen to
    # plan-project.sh; copy both (and the projector's sibling deps) in.
    cp "$_REPO_ROOT/.claude/scripts/lib/gitbug-store-lock.sh" \
        "$IGNITED_ROOT/.claude/scripts/lib/gitbug-store-lock.sh"
    cp "$_REPO_ROOT/.claude/scripts/plan-project.sh" \
        "$IGNITED_ROOT/.claude/scripts/plan-project.sh"
    local planbug="$_REPO_ROOT/.claude/scripts/plan-bug.sh"

    IGNITED_SLUG="2026-07-28-a-fixture-plan"
    cd "$IGNITED_ROOT" || return 1
    IGNITED_ID="$(bash "$planbug" new --slug "$IGNITED_SLUG" --title "A fixture plan" \
        --type tooling --release patch --body "overview")"

    cat >"$IGNITED_ROOT/plans/INDEX.md" <<EOF
# InductiveKeyPath — Plans Index

| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [2026-07-09-fileonly](2026-07-09-fileonly.md) | File Only Plan | 0.1.0 | complete | [0.1.0](https://github.com/rvsrvs/InductiveKeyPaths/releases/tag/0.1.0) |
| [${IGNITED_SLUG}](${IGNITED_SLUG}.md) | A fixture plan | — (pending) | in-progress | — |
EOF
}

teardown_ignited_fixture() {
    cd "$_IGN_OLD_PWD" || return 1
    rm -rf "$IGNITED_ROOT"
    unset IGNITED_ROOT _IGN_OLD_PWD IGNITED_SLUG IGNITED_ID
}

@test "set-row: missing args exits 1" {
    bash "$PLAN_INDEX" init
    run bash "$PLAN_INDEX" set-row
    [ "$status" -eq 1 ]
    run bash "$PLAN_INDEX" set-row 3
    [ "$status" -eq 1 ]
}

@test "set-row: additive edit fills exactly the target row (file fallback)" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 3 "Keep Me" "0.3.0"
    bash "$PLAN_INDEX" add 4 "Fill Me" --release minor
    bash "$PLAN_INDEX" set-row 4 \
        "https://github.com/test/testrepo/releases/tag/0.4.0"
    # target row filled
    local row; row=$(grep "\[4\](Plan4.md)" "$FIXTURE_ROOT/plans/INDEX.md")
    [[ "$row" == *"| 0.4.0 |"* ]]
    [[ "$row" == *"| complete |"* ]]
    # the other row is byte-untouched
    grep -q "| \[3\](Plan3.md) | Keep Me | 0.3.0 | in-progress | — |" \
        "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "set-row: under partial ignition, no file-only row is dropped and the row matches the projection" {
    _gitbug_available || skip "git-bug not installed"
    setup_ignited_fixture

    # Sanity: ignition is active — `add` short-circuits to a whole-file regen.
    run bash "$PLAN_INDEX" add zzz "Z" --release patch
    [ "$status" -eq 0 ]
    [[ "$output" == *"regenerated from the kind:plan git-bug graph"* ]] ||
        [[ "$output" == *"regenerated"* ]]

    # Restore the seeded INDEX (the regen above rewrote it from the 1-bug store).
    cat >"$IGNITED_ROOT/plans/INDEX.md" <<EOF
# InductiveKeyPath — Plans Index

| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [2026-07-09-fileonly](2026-07-09-fileonly.md) | File Only Plan | 0.1.0 | complete | [0.1.0](https://github.com/rvsrvs/InductiveKeyPaths/releases/tag/0.1.0) |
| [${IGNITED_SLUG}](${IGNITED_SLUG}.md) | A fixture plan | — (pending) | in-progress | — |
EOF

    # The additive edit under ignition must NOT regen: the file-only row survives.
    run bash "$PLAN_INDEX" set-row "$IGNITED_SLUG" \
        "https://github.com/rvsrvs/InductiveKeyPaths/releases/tag/0.3.9"
    [ "$status" -eq 0 ]
    grep -q "| \[2026-07-09-fileonly\](2026-07-09-fileonly.md) | File Only Plan | 0.1.0 | complete |" \
        "$IGNITED_ROOT/plans/INDEX.md"

    # The additive row is byte-identical to the projection once the plan lands.
    local additive_row
    additive_row=$(grep -F "$IGNITED_SLUG" "$IGNITED_ROOT/plans/INDEX.md")
    git bug bug label new "$IGNITED_ID" "landed:0.3.9" >/dev/null
    local projected_row
    projected_row=$(bash "$_REPO_ROOT/.claude/scripts/plan-project.sh" index --stdout |
        grep -F "$IGNITED_SLUG")

    teardown_ignited_fixture
    [ "$additive_row" = "$projected_row" ]
}
