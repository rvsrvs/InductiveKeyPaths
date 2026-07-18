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

@test "add: row has 6 columns" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 3 "Title" "0.3.0"
    local row; row=$(grep "\[3\](Plan3.md)" "$FIXTURE_ROOT/plans/INDEX.md")
    # Count pipes: a 6-column row has 7 pipes
    local pipes; pipes=$(echo "$row" | tr -cd '|' | wc -c | tr -d ' ')
    [ "$pipes" -eq 7 ]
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
# complete
# ---------------------------------------------------------------------------

@test "complete: status changes to 'complete'" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 3 "Title" "0.3.0"
    bash "$PLAN_INDEX" complete 3 "https://github.com/test/repo/pull/9" \
        "https://github.com/test/repo/releases/tag/0.3.0"
    grep -q "| \[3\].*| complete |" "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "complete: PR link is set" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 3 "Title" "0.3.0"
    bash "$PLAN_INDEX" complete 3 "https://github.com/test/repo/pull/9" \
        "https://github.com/test/repo/releases/tag/0.3.0"
    grep -q "\[PR\](https://github.com/test/repo/pull/9)" "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "complete: tag link uses basename of tag_url as label" {
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 3 "Title" "0.3.0"
    bash "$PLAN_INDEX" complete 3 "—" \
        "https://github.com/test/repo/releases/tag/0.3.0"
    grep -q "\[0.3.0\](https://github.com/test/repo/releases/tag/0.3.0)" \
        "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "complete: exits 1 when plan not in index" {
    bash "$PLAN_INDEX" init
    run bash "$PLAN_INDEX" complete 99 "—" "https://example.com/tag/0.99.0"
    [ "$status" -eq 1 ]
}

# ---------------------------------------------------------------------------
# check
# ---------------------------------------------------------------------------

@test "check: exits 0 when no tags exist" {
    bash "$PLAN_INDEX" init
    run bash "$PLAN_INDEX" check
    [ "$status" -eq 0 ]
}

@test "check: exits 0 when all tagged plans are complete" {
    add_plan_final_commit 2.5 20 "0.2.5"
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 2.5 "Latest" "0.2.5"
    bash "$PLAN_INDEX" complete 2.5 "—" \
        "https://github.com/test/testrepo/releases/tag/0.2.5"
    run bash "$PLAN_INDEX" check
    [ "$status" -eq 0 ]
}

@test "check: exits 1 when a tagged plan still shows in-progress" {
    add_plan_final_commit 2.5 20 "0.2.5"
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 2.5 "Latest" "0.2.5"   # left as in-progress
    run bash "$PLAN_INDEX" check
    [ "$status" -eq 1 ]
}

@test "check: output names the stale plan" {
    add_plan_final_commit 2.5 20 "0.2.5"
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 2.5 "Latest" "0.2.5"
    run bash "$PLAN_INDEX" check
    [[ "$output" == *"2.5"* ]]
}

@test "check: --dry-run alias behaves identically to check" {
    add_plan_final_commit 2.5 20 "0.2.5"
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 2.5 "Latest" "0.2.5"
    run bash "$PLAN_INDEX" check
    local check_status="$status"
    run bash "$PLAN_INDEX" repair --dry-run
    [ "$status" -eq "$check_status" ]
}

# ---------------------------------------------------------------------------
# repair
# ---------------------------------------------------------------------------

@test "repair: exits 0 when index is already clean" {
    add_plan_final_commit 2.5 20 "0.2.5"
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 2.5 "Latest" "0.2.5"
    bash "$PLAN_INDEX" complete 2.5 "—" \
        "https://github.com/test/testrepo/releases/tag/0.2.5"
    run bash "$PLAN_INDEX" repair
    [ "$status" -eq 0 ]
}

@test "repair: fixes stale row in-place" {
    add_plan_final_commit 2.5 20 "0.2.5"
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 2.5 "Latest" "0.2.5"   # in-progress

    bash "$PLAN_INDEX" repair

    grep -q "| \[2.5\].*| complete |" "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "repair --dry-run: does not modify file" {
    add_plan_final_commit 2.5 20 "0.2.5"
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 2.5 "Latest" "0.2.5"
    local before; before=$(cat "$FIXTURE_ROOT/plans/INDEX.md")

    run bash "$PLAN_INDEX" repair --dry-run
    [ "$status" -eq 1 ]

    local after; after=$(cat "$FIXTURE_ROOT/plans/INDEX.md")
    [ "$before" = "$after" ]
}

@test "repair: picks up PR number from git log" {
    add_plan_final_commit 2.5 42 "0.2.5"
    bash "$PLAN_INDEX" init
    bash "$PLAN_INDEX" add 2.5 "Latest" "0.2.5"

    bash "$PLAN_INDEX" repair

    grep -q "pull/42" "$FIXTURE_ROOT/plans/INDEX.md"
}

@test "repair: unknown command exits 1" {
    run bash "$PLAN_INDEX" foobar
    [ "$status" -eq 1 ]
}
