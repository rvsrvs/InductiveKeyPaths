#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/plan-project.sh — the READ path (projector) over
# git-bug for the plan-tracking CRDT DAG
# (Plan 2026-07-28-plans-as-a-git-bug-backed-crdt-dag, Phase 3).
#
# Two headline properties the phase requires, expressed as executable fixtures:
#
#   IDEMPOTENCY   — `plan <id>` and `index` produce byte-identical output on a
#                   repeated run against an unchanged graph (D6). A projection
#                   diff is only meaningful if regeneration is stable.
#   READY-SET     — on a fixture DAG, `ready <id>` partitions the not-complete
#                   nodes into exactly the expected READY / BLOCKED sets: a node
#                   is READY iff every one of its deps is `complete`. This is the
#                   route-verify-style assertion for the read path.
#
# Plus: topo order respects dependency edges, checklist markers derive from
# status, the projector reads ONLY kind:plan bugs (a kind:bug bug is rejected),
# and the argument guards fire.
#
# The write path (plan-bug.sh) builds the fixture graph, so this suite exercises
# the two scripts together exactly as the tooling uses them. The whole suite
# skips cleanly on a host without git-bug.

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    PROJECT="$ROOT/.claude/scripts/plan-project.sh"
    PLANBUG="$ROOT/.claude/scripts/plan-bug.sh"
    SLUG="2026-07-28-a-fixture-plan"
}

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 || { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# A hermetic repo with a configured git-bug user (mirrors plan-bug.bats).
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
    mkdir -p "$TMP/plans"
    cd "$TMP" || return 1
}

teardown_repo() {
    cd "$OLD_PWD" || return 1
    rm -rf "$TMP"
    unset TMP OLD_PWD REAL_GIT
}

# build_fixture_dag — create a plan-bug with a two-root DAG:
#   housekeeping → label-grammar → crud → projector      (a chain)
#   docs                                                 (an independent root)
# and set housekeeping/label-grammar complete, crud in-progress. Echoes the id.
# The resulting ready-set is then deterministic:
#   READY  : crud (both deps complete), docs (a root)
#   BLOCKED: projector (dep crud is in-progress)
build_fixture_dag() {
    local id
    id="$("$BREW_BASH" "$PLANBUG" new --slug "$SLUG" --title "A fixture plan" \
        --type tooling --release patch --body "overview")"
    "$BREW_BASH" "$PLANBUG" phase-add --plan "$id" --node housekeeping --body "## Goal"$'\n'"Guard."
    "$BREW_BASH" "$PLANBUG" phase-add --plan "$id" --node label-grammar --deps housekeeping --body "## Goal"$'\n'"Grammar."
    "$BREW_BASH" "$PLANBUG" phase-add --plan "$id" --node crud --deps label-grammar --body "## Goal"$'\n'"CRUD."
    "$BREW_BASH" "$PLANBUG" phase-add --plan "$id" --node projector --deps crud --body "## Goal"$'\n'"Project."
    "$BREW_BASH" "$PLANBUG" phase-add --plan "$id" --node docs --body "## Goal"$'\n'"Docs."
    "$BREW_BASH" "$PLANBUG" phase-status --plan "$id" --node housekeeping --state complete
    "$BREW_BASH" "$PLANBUG" phase-status --plan "$id" --node label-grammar --state complete
    "$BREW_BASH" "$PLANBUG" phase-status --plan "$id" --node crud --state in-progress
    printf '%s' "$id"
}

# =========================================================================
# Argument / dispatch guards (no git-bug needed)
# =========================================================================

@test "no subcommand → usage, exit 1" {
    run "$BREW_BASH" "$PROJECT"
    [ "$status" -eq 1 ]
}

@test "unknown subcommand → exit 1" {
    run "$BREW_BASH" "$PROJECT" frobnicate
    [ "$status" -eq 1 ]
}

@test "plan without an id → exit 1" {
    run "$BREW_BASH" "$PROJECT" plan
    [ "$status" -eq 1 ]
}

@test "ready without an id → exit 1" {
    run "$BREW_BASH" "$PROJECT" ready
    [ "$status" -eq 1 ]
}

# =========================================================================
# Read-path discriminator: only kind:plan bugs are projected (Emphasis A / D3)
# =========================================================================

@test "plan rejects a kind:bug bug" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(git bug bug new --non-interactive -t realbug -m x | head -n1 | awk '{print $1}')"
    git bug bug label new "$id" kind:bug >/dev/null
    run "$BREW_BASH" "$PROJECT" plan "$id"
    teardown_repo
    [ "$status" -eq 1 ]
    [[ "$output" == *"not a kind:plan"* ]]
}

@test "ready rejects a kind:bug bug" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(git bug bug new --non-interactive -t realbug -m x | head -n1 | awk '{print $1}')"
    git bug bug label new "$id" kind:bug >/dev/null
    run "$BREW_BASH" "$PROJECT" ready "$id"
    teardown_repo
    [ "$status" -eq 1 ]
}

# =========================================================================
# Idempotency — byte-stable projection (D6)
# =========================================================================

@test "plan <id> is byte-idempotent across two runs" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(build_fixture_dag)"
    a="$("$BREW_BASH" "$PROJECT" plan "$id" --stdout)"
    b="$("$BREW_BASH" "$PROJECT" plan "$id" --stdout)"
    teardown_repo
    [ "$a" = "$b" ]
    [ -n "$a" ]
}

@test "index is byte-idempotent across two runs" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    build_fixture_dag >/dev/null
    a="$("$BREW_BASH" "$PROJECT" index --stdout)"
    b="$("$BREW_BASH" "$PROJECT" index --stdout)"
    teardown_repo
    [ "$a" = "$b" ]
}

@test "plan writes plans/<slug>.md when not --stdout" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(build_fixture_dag)"
    "$BREW_BASH" "$PROJECT" plan "$id" >/dev/null
    present=0
    [ -f "$TMP/plans/$SLUG.md" ] && present=1
    teardown_repo
    [ "$present" -eq 1 ]
}

# =========================================================================
# Projection staleness guard — closes the read-modify-(no sync)-reproject race
# (the whole shared plan-project.sh overwrite point, not one caller at a time)
# =========================================================================

@test "plan refuses to overwrite plans/<slug>.md hand-edited since the last projection" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(build_fixture_dag)"
    "$BREW_BASH" "$PROJECT" plan "$id" >/dev/null # establishes the sentinel
    printf 'HAND-EDITED, NOT YET PUSHED TO GIT-BUG\n' >>"$TMP/plans/$SLUG.md"
    edited="$(cat "$TMP/plans/$SLUG.md")"
    run "$BREW_BASH" "$PROJECT" plan "$id"
    after="$(cat "$TMP/plans/$SLUG.md")"
    teardown_repo
    [ "$status" -eq 1 ]
    [[ "$output" == *"was modified since the last projection"* ]]
    [ "$after" = "$edited" ] # the hand-edit must survive untouched
}

@test "plan --force overwrites a hand-edited plans/<slug>.md despite the guard" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(build_fixture_dag)"
    "$BREW_BASH" "$PROJECT" plan "$id" >/dev/null
    printf 'HAND-EDITED, NOT YET PUSHED TO GIT-BUG\n' >>"$TMP/plans/$SLUG.md"
    run "$BREW_BASH" "$PROJECT" plan "$id" --force
    after="$(cat "$TMP/plans/$SLUG.md")"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$after" != *"HAND-EDITED"* ]]
}

@test "plan does not block a pre-existing plans/<slug>.md that predates the guard" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(build_fixture_dag)"
    # A file that exists on disk but was never written BY this script (no
    # sentinel recorded yet) must not be treated as drift.
    printf 'pre-existing content, never projected by this guard\n' >"$TMP/plans/$SLUG.md"
    run "$BREW_BASH" "$PROJECT" plan "$id"
    teardown_repo
    [ "$status" -eq 0 ]
}

@test "plan re-run after a clean projection (no hand-edit) is not blocked" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(build_fixture_dag)"
    "$BREW_BASH" "$PROJECT" plan "$id" >/dev/null
    run "$BREW_BASH" "$PROJECT" plan "$id"
    teardown_repo
    [ "$status" -eq 0 ]
}

@test "index refuses to overwrite plans/INDEX.md hand-edited since the last projection" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    build_fixture_dag >/dev/null
    "$BREW_BASH" "$PROJECT" index >/dev/null
    printf 'HAND-EDITED, NOT YET PUSHED TO GIT-BUG\n' >>"$TMP/plans/INDEX.md"
    edited="$(cat "$TMP/plans/INDEX.md")"
    run "$BREW_BASH" "$PROJECT" index
    after="$(cat "$TMP/plans/INDEX.md")"
    teardown_repo
    [ "$status" -eq 1 ]
    [[ "$output" == *"was modified since the last projection"* ]]
    [ "$after" = "$edited" ]
}

@test "index --force overwrites a hand-edited plans/INDEX.md despite the guard" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    build_fixture_dag >/dev/null
    "$BREW_BASH" "$PROJECT" index >/dev/null
    printf 'HAND-EDITED, NOT YET PUSHED TO GIT-BUG\n' >>"$TMP/plans/INDEX.md"
    run "$BREW_BASH" "$PROJECT" index --force
    after="$(cat "$TMP/plans/INDEX.md")"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$after" != *"HAND-EDITED"* ]]
}

# =========================================================================
# Ready-set partition — route-verify-style fixture assertion
# =========================================================================

@test "ready partitions the fixture DAG into the expected READY / BLOCKED sets" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(build_fixture_dag)"
    out="$("$BREW_BASH" "$PROJECT" ready "$id")"
    teardown_repo
    # crud: both deps complete → READY. docs: a root → READY.
    [[ "$out" == *"READY crud"* ]]
    [[ "$out" == *"READY docs"* ]]
    # projector: dep crud is in-progress → BLOCKED on crud.
    [[ "$out" == *"BLOCKED projector (waiting on crud)"* ]]
    # completed phases appear in neither set.
    [[ "$out" != *"housekeeping"* ]]
    [[ "$out" != *"label-grammar"* ]]
    # summary line.
    [[ "$out" == *"2 ready, 1 blocked"* ]]
}

@test "completing a phase unblocks its dependent (ready set is recomputed from status)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(build_fixture_dag)"
    "$BREW_BASH" "$PLANBUG" phase-status --plan "$id" --node crud --state complete
    out="$("$BREW_BASH" "$PROJECT" ready "$id")"
    teardown_repo
    # crud now complete → projector becomes READY, and crud drops out.
    [[ "$out" == *"READY projector"* ]]
    [[ "$out" == *"READY docs"* ]]
    [[ "$out" != *"crud"* ]]
    [[ "$out" == *"2 ready, 0 blocked"* ]]
}

# =========================================================================
# Topo order + status-derived checklist markers
# =========================================================================

@test "plan renders phases in dependency (topo) order, not comment order" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(build_fixture_dag)"
    md="$("$BREW_BASH" "$PROJECT" plan "$id" --stdout)"
    teardown_repo
    # In the per-phase sections a dependency must appear before its dependent.
    # shellcheck disable=SC2016  # backticks are literal markdown code spans in the heading pattern, not shell
    hk="$(grep -n '^## Phase `housekeeping`' <<<"$md" | head -1 | cut -d: -f1)"
    # shellcheck disable=SC2016
    lg="$(grep -n '^## Phase `label-grammar`' <<<"$md" | head -1 | cut -d: -f1)"
    # shellcheck disable=SC2016
    cr="$(grep -n '^## Phase `crud`' <<<"$md" | head -1 | cut -d: -f1)"
    # shellcheck disable=SC2016
    pr="$(grep -n '^## Phase `projector`' <<<"$md" | head -1 | cut -d: -f1)"
    [ "$hk" -lt "$lg" ]
    [ "$lg" -lt "$cr" ]
    [ "$cr" -lt "$pr" ]
}

@test "checklist markers derive from status labels" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(build_fixture_dag)"
    "$BREW_BASH" "$PLANBUG" phase-status --plan "$id" --node docs --state blocked
    md="$("$BREW_BASH" "$PROJECT" plan "$id" --stdout)"
    teardown_repo
    # complete → [x], in-progress → [~], not-started → [ ], blocked → [!].
    [[ "$md" == *"| housekeeping | [x] complete |"* ]]
    [[ "$md" == *"| crud | [~] in-progress |"* ]]
    [[ "$md" == *"| projector | [ ] not-started |"* ]]
    [[ "$md" == *"| docs | [!] blocked |"* ]]
}

@test "plan projection re-emits create-message preamble (non-phase authoring)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$("$BREW_BASH" "$PLANBUG" new --slug "$SLUG" --title "Preamble plan" \
        --type tooling --release patch --body $'## Overview\n\nKeep this prose.\n\n## Decision Log\n\nD1 stays.')"
    "$BREW_BASH" "$PLANBUG" phase-add --plan "$id" --node phase-0 \
        --body $'## Phase 0\n\n- [ ] do thing'
    md="$("$BREW_BASH" "$PROJECT" plan "$id" --stdout)"
    teardown_repo
    [[ "$md" == *"## Overview"* ]]
    [[ "$md" == *"Keep this prose."* ]]
    [[ "$md" == *"## Decision Log"* ]]
    [[ "$md" == *"D1 stays."* ]]
    # Preamble appears before the glance table.
    ov="$(grep -n '^## Overview$' <<<"$md" | head -1 | cut -d: -f1)"
    gl="$(grep -n '^## Phases at a Glance$' <<<"$md" | head -1 | cut -d: -f1)"
    [ -n "$ov" ] && [ -n "$gl" ] && [ "$ov" -lt "$gl" ]
}

@test "phase body checklist bullets track status labels" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$("$BREW_BASH" "$PLANBUG" new --slug "$SLUG" --title "Checklist plan" \
        --type tooling --release patch --body "overview")"
    "$BREW_BASH" "$PLANBUG" phase-add --plan "$id" --node phase-0 \
        --body $'Goal.\n\n- [ ] step one\n- [ ] step two'
    "$BREW_BASH" "$PLANBUG" phase-status --plan "$id" --node phase-0 --state complete
    md="$("$BREW_BASH" "$PROJECT" plan "$id" --stdout)"
    teardown_repo
    # Stored body still has [ ] in the bug; projection rewrites to [x].
    [[ "$md" == *"- [x] step one"* ]]
    [[ "$md" == *"- [x] step two"* ]]
    [[ "$md" != *"- [ ] step"* ]]
}

# =========================================================================
# index row shape — version/tag derived from landed: (D7)
# =========================================================================

@test "index renders a pending row for an un-landed plan and a versioned row after landed:" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(build_fixture_dag)"
    # Use per-call GITBUG_SNAPSHOT_FILE paths so each index call gets a fresh
    # fetch. The direct git bug bug label new below bypasses plan-bug.sh (and its
    # gitbug_snapshot_invalidate call), so without isolation the second index call
    # would read a stale cache that does not yet have the landed: label.
    SNAP1="/tmp/gitbug-snap-test-idx-pending-$$.json"
    SNAP2="/tmp/gitbug-snap-test-idx-landed-$$.json"
    pending="$(GITBUG_SNAPSHOT_FILE="$SNAP1" "$BREW_BASH" "$PROJECT" index --stdout)"
    # Stamp a landed: label directly (land's tag path is tested in plan-bug.bats).
    git bug bug label new "$id" "landed:0.3.9" >/dev/null
    landed="$(GITBUG_SNAPSHOT_FILE="$SNAP2" "$BREW_BASH" "$PROJECT" index --stdout)"
    rm -f "$SNAP1" "$SNAP2"
    teardown_repo
    [[ "$pending" == *"| [$SLUG]($SLUG.md) | A fixture plan | — (pending) | in-progress | — |"* ]]
    [[ "$landed" == *"| A fixture plan | 0.3.9 | complete | [0.3.9]("* ]]
}

@test "index projection banner is whole-store do-not-edit (3c9625e)" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    build_fixture_dag >/dev/null
    out="$("$BREW_BASH" "$PROJECT" index --stdout)"
    teardown_repo
    [[ "$out" == *"do not edit by hand"* ]]
    [[ "$out" == *"Whole store only"* ]]
    [[ "$out" == *"Sorted by plan date, then landed version"* ]]
    [[ "$out" != *"Hybrid INDEX ledger"* ]]
}

# =========================================================================
# Phases-at-a-Glance header schema — two-column, not three-column (ac7ad88e)
# =========================================================================

@test "plan projection uses two-column glance header '| Phase | Status |'" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$(build_fixture_dag)"
    md="$("$BREW_BASH" "$PROJECT" plan "$id" --stdout)"
    teardown_repo
    [[ "$md" == *"| Phase | Status |"* ]]
    [[ "$md" != *"| # | Title | Delivers |"* ]]
}

@test "index_sort_key: date primary, landed semver secondary, pending last" {
    # plan-project.sh is sourceable (main only runs when executed).
    # shellcheck disable=SC1090,SC1091
    source "$PROJECT"
    out="$(
        {
            index_sort_key "2026-07-18-plan-implement-workflow" "0.2.5"
            echo
            index_sort_key "2026-07-18-gadt-keypath" "0.2.6"
            echo
            index_sort_key "2026-07-18-gadt-constructor" "0.2.7"
            echo
            index_sort_key "2026-07-18-pending-plan" ""
            echo
            index_sort_key "2026-07-19-later" "0.2.8"
            echo
        } | LC_ALL=C sort -t $'\t' -k1,1 -k2,2n -k3,3 -k4,4 | cut -f4
    )"
    # Expected order: 0.2.5, 0.2.6, 0.2.7, pending (same day), then next day.
    expected=$'2026-07-18-plan-implement-workflow\n2026-07-18-gadt-keypath\n2026-07-18-gadt-constructor\n2026-07-18-pending-plan\n2026-07-19-later'
    [[ "$out" == "$expected" ]]
}

# =========================================================================
# Postamble re-emission (bug 94c176b part a): a comment opening with the
# `<!-- postamble -->` marker is trailing content (e.g. "## Open Questions")
# that must be re-emitted after the last phase section, separated by "---",
# and must never be mistaken for a superseding preamble comment.
# =========================================================================

@test "plan projection re-emits a postamble comment after the last phase section" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$("$BREW_BASH" "$PLANBUG" new --slug "$SLUG" --title "Postamble plan" \
        --type tooling --release patch --body "## Overview"$'\n\n'"Keep this prose.")"
    "$BREW_BASH" "$PLANBUG" phase-add --plan "$id" --node phase-0 \
        --body $'## Phase 0\n\n- [ ] do thing'
    git bug bug comment new "$id" -m "$(printf '<!-- postamble -->\n\n## Open Questions\n\nWhat about X?\n')" >/dev/null
    md="$("$BREW_BASH" "$PROJECT" plan "$id" --stdout)"
    teardown_repo
    [[ "$md" == *"## Open Questions"* ]]
    [[ "$md" == *"What about X?"* ]]
    # The postamble comes after the last phase section, separated by "---".
    # shellcheck disable=SC2016  # backtick is a literal markdown code span, not shell
    phase_line="$(grep -n '^## Phase `phase-0`' <<<"$md" | head -1 | cut -d: -f1)"
    oq_line="$(grep -n '^## Open Questions$' <<<"$md" | head -1 | cut -d: -f1)"
    [ -n "$phase_line" ] && [ -n "$oq_line" ] && [ "$phase_line" -lt "$oq_line" ]
}

@test "plan projection is idempotent when a postamble comment is present" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$("$BREW_BASH" "$PLANBUG" new --slug "$SLUG" --title "Postamble idempotency" \
        --type tooling --release patch --body "overview")"
    "$BREW_BASH" "$PLANBUG" phase-add --plan "$id" --node phase-0 \
        --body $'Goal.\n\n- [ ] step one'
    git bug bug comment new "$id" -m "$(printf '<!-- postamble -->\n\n## Open Questions\n\nWhat about X?\n')" >/dev/null
    md1="$("$BREW_BASH" "$PROJECT" plan "$id" --stdout)"
    md2="$("$BREW_BASH" "$PROJECT" plan "$id" --stdout)"
    teardown_repo
    [ -n "$md1" ]
    [ "$md1" = "$md2" ]
}

@test "a postamble-marked comment is never mistaken for the preamble" {
    gitbug_available || skip "git-bug not installed"
    setup_repo
    id="$("$BREW_BASH" "$PLANBUG" new --slug "$SLUG" --title "Postamble vs preamble" \
        --type tooling --release patch --body "## Overview"$'\n\n'"Original preamble.")"
    "$BREW_BASH" "$PLANBUG" phase-add --plan "$id" --node phase-0 \
        --body $'## Phase 0\n\n- [ ] do thing'
    git bug bug comment new "$id" -m "$(printf '<!-- postamble -->\n\n## Open Questions\n\nA postamble question.\n')" >/dev/null
    md="$("$BREW_BASH" "$PROJECT" plan "$id" --stdout)"
    teardown_repo
    # The preamble is still the original create-message content, not superseded
    # by the postamble; the postamble appears too, but strictly after it.
    [[ "$md" == *"Original preamble."* ]]
    [[ "$md" == *"A postamble question."* ]]
    pre_line="$(grep -n 'Original preamble\.' <<<"$md" | head -1 | cut -d: -f1)"
    post_line="$(grep -n 'A postamble question\.' <<<"$md" | head -1 | cut -d: -f1)"
    [ -n "$pre_line" ] && [ -n "$post_line" ] && [ "$pre_line" -lt "$post_line" ]
}
