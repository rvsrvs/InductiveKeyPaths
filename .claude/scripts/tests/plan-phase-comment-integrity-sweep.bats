#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/plan-phase-comment-integrity-sweep.sh — detects
# header-only phase comments left by plan-bug.sh's bulk-import path (the
# content-loss root cause behind design-concern bug 7b49bcc; distinct from the
# projection-clobber race the plan-project.sh staleness guard addresses).
#
# The suite deliberately injects a stub comment BY HAND (a bare
# `plan-labels.sh header` line with no phase_md) rather than going through
# `plan-bug.sh import`, so the fixture stays a precise unit of the exact defect
# shape regardless of whether/when the import path itself gets fixed.

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    SWEEP="$ROOT/.claude/scripts/plan-phase-comment-integrity-sweep.sh"
    PLANBUG="$ROOT/.claude/scripts/plan-bug.sh"
    LABELS="$ROOT/.claude/scripts/plan-labels.sh"
    SLUG="2026-08-12-a-fixture-plan"
}

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 || { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# A hermetic repo with a configured git-bug user (mirrors plan-project.bats).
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

# inject_stub_phase <id> <node> — add ONLY the write-once header as a comment,
# plus the node's not-started label, bypassing plan-bug.sh's phase-add (which
# correctly includes body). Reproduces exactly what plan-bug.sh's bulk
# `_cmd_import_body` writes today (bug 7b49bcc).
inject_stub_phase() {
    local id="$1" node="$2" header label
    header="$("$BREW_BASH" "$LABELS" header "$node" "")"
    git bug bug comment new "$id" -m "$header" >/dev/null
    label="$("$BREW_BASH" "$LABELS" emit phase "$node" not-started)"
    git bug bug label new "$id" "$label" >/dev/null
}

# =========================================================================

@test "no stub comments → clean report, exit 0" {
    gitbug_available || skip "git-bug not available"
    setup_repo
    local id
    id="$("$BREW_BASH" "$PLANBUG" new --slug "$SLUG" --title "A fixture plan" \
        --type tooling --release patch --body "overview")"
    "$BREW_BASH" "$PLANBUG" phase-add --plan "$id" --node phase-0 --body "## Goal"$'\n'"Real content."

    run "$BREW_BASH" "$SWEEP" --status all
    [ "$status" -eq 0 ]
    [[ "$output" == *"no stub phase comments found"* ]]
    teardown_repo
}

@test "stub with matching file content → REPAIRABLE verdict, exit 1" {
    gitbug_available || skip "git-bug not available"
    setup_repo
    local id
    id="$("$BREW_BASH" "$PLANBUG" new --slug "$SLUG" --title "A fixture plan" \
        --type tooling --release patch --body "overview")"
    inject_stub_phase "$id" "phase-1"
    cat >"$TMP/plans/$SLUG.md" <<'EOF'
# A fixture plan

> **Release:** patch

---

A fixture preamble paragraph.

## Phase 1 — Stub Node
Real recovered content for phase 1.
- [ ] a checklist item
EOF

    run "$BREW_BASH" "$SWEEP" --status all
    [ "$status" -eq 1 ]
    [[ "$output" == *$'\t'"phase-1"$'\t'"REPAIRABLE"* ]]
    teardown_repo
}

@test "stub with no matching plan file → NEEDS-MANUAL-REVIEW verdict, exit 1" {
    gitbug_available || skip "git-bug not available"
    setup_repo
    local id
    id="$("$BREW_BASH" "$PLANBUG" new --slug "$SLUG" --title "A fixture plan" \
        --type tooling --release patch --body "overview")"
    inject_stub_phase "$id" "phase-1"
    # deliberately no plans/$SLUG.md

    run "$BREW_BASH" "$SWEEP" --status all
    [ "$status" -eq 1 ]
    [[ "$output" == *$'\t'"phase-1"$'\t'"NEEDS-MANUAL-REVIEW"* ]]
    teardown_repo
}

@test "stub with file present but its phase section also bare → NEEDS-MANUAL-REVIEW" {
    gitbug_available || skip "git-bug not available"
    setup_repo
    local id
    id="$("$BREW_BASH" "$PLANBUG" new --slug "$SLUG" --title "A fixture plan" \
        --type tooling --release patch --body "overview")"
    inject_stub_phase "$id" "phase-1"
    cat >"$TMP/plans/$SLUG.md" <<'EOF'
# A fixture plan

> **Release:** patch

---

A fixture preamble paragraph.

## Phase 1 — Stub Node
## Phase 2 — Next
Something for phase 2.
EOF

    run "$BREW_BASH" "$SWEEP" --status all
    [ "$status" -eq 1 ]
    [[ "$output" == *$'\t'"phase-1"$'\t'"NEEDS-MANUAL-REVIEW"* ]]
    teardown_repo
}

@test "--repair --dry-run prints WOULD-REPAIR and does not mutate the store" {
    gitbug_available || skip "git-bug not available"
    setup_repo
    local id
    id="$("$BREW_BASH" "$PLANBUG" new --slug "$SLUG" --title "A fixture plan" \
        --type tooling --release patch --body "overview")"
    inject_stub_phase "$id" "phase-1"
    cat >"$TMP/plans/$SLUG.md" <<'EOF'
# A fixture plan

> **Release:** patch

---

A fixture preamble paragraph.

## Phase 1 — Stub Node
Real recovered content for phase 1.
EOF

    run "$BREW_BASH" "$SWEEP" --status all --repair --dry-run
    [[ "$output" == *"WOULD-REPAIR"* || "$stderr" == *"WOULD-REPAIR"* ]]

    # Store must still be unrepaired: re-running plain detection still flags it.
    run "$BREW_BASH" "$SWEEP" --status all
    [ "$status" -eq 1 ]
    [[ "$output" == *"REPAIRABLE"* ]]
    teardown_repo
}

@test "--repair pushes real content back into git-bug, clearing the stub" {
    gitbug_available || skip "git-bug not available"
    setup_repo
    local id
    id="$("$BREW_BASH" "$PLANBUG" new --slug "$SLUG" --title "A fixture plan" \
        --type tooling --release patch --body "overview")"
    inject_stub_phase "$id" "phase-1"
    cat >"$TMP/plans/$SLUG.md" <<'EOF'
# A fixture plan

> **Release:** patch

---

A fixture preamble paragraph.

## Phase 1 — Stub Node
Real recovered content for phase 1.
- [ ] a checklist item
EOF

    run "$BREW_BASH" "$SWEEP" --status all --repair
    [ "$status" -eq 0 ]

    run "$BREW_BASH" "$SWEEP" --status all
    [ "$status" -eq 0 ]
    [[ "$output" == *"no stub phase comments found"* ]]
    teardown_repo
}

# =========================================================================
# --exclude-slug — for a slug with unresolved duplicate plan-bugs, where
# plan-reimport.sh's slug-based resolution could target the wrong duplicate
# (bug 0e2d247 fix #3 sequencing constraint).
# =========================================================================

@test "--exclude-slug skips repair for the named slug but still reports its REPAIRABLE verdict" {
    gitbug_available || skip "git-bug not available"
    setup_repo
    local id
    id="$("$BREW_BASH" "$PLANBUG" new --slug "$SLUG" --title "A fixture plan" \
        --type tooling --release patch --body "overview")"
    inject_stub_phase "$id" "phase-1"
    cat >"$TMP/plans/$SLUG.md" <<'EOF'
# A fixture plan

> **Release:** patch

---

A fixture preamble paragraph.

## Phase 1 — Stub Node
Real recovered content for phase 1.
- [ ] a checklist item
EOF

    run "$BREW_BASH" "$SWEEP" --status all --repair --exclude-slug "$SLUG"
    [ "$status" -eq 1 ]
    [[ "$output" == *$'\t'"phase-1"$'\t'"REPAIRABLE"* ]]
    [[ "$output" == *"SKIPPING slug=$SLUG"* ]]

    # Store must still be unrepaired — excluding it must not have run plan-reimport.sh.
    run "$BREW_BASH" "$SWEEP" --status all
    [ "$status" -eq 1 ]
    [[ "$output" == *"REPAIRABLE"* ]]
    teardown_repo
}

@test "--exclude-slug does not affect repair of a different, non-excluded slug" {
    gitbug_available || skip "git-bug not available"
    setup_repo
    local id other_slug other_id
    other_slug="2026-08-12-b-other-fixture-plan"
    id="$("$BREW_BASH" "$PLANBUG" new --slug "$SLUG" --title "A fixture plan" \
        --type tooling --release patch --body "overview")"
    other_id="$("$BREW_BASH" "$PLANBUG" new --slug "$other_slug" --title "Other fixture plan" \
        --type tooling --release patch --body "overview")"
    inject_stub_phase "$id" "phase-1"
    inject_stub_phase "$other_id" "phase-1"
    cat >"$TMP/plans/$SLUG.md" <<'EOF'
# A fixture plan

> **Release:** patch

---

A fixture preamble paragraph.

## Phase 1 — Stub Node
Real recovered content for phase 1.
EOF
    cat >"$TMP/plans/$other_slug.md" <<'EOF'
# Other fixture plan

> **Release:** patch

---

Another fixture preamble paragraph.

## Phase 1 — Stub Node
Real recovered content for the other plan's phase 1.
EOF

    run "$BREW_BASH" "$SWEEP" --status all --repair --exclude-slug "$SLUG"
    [ "$status" -eq 1 ]
    # The excluded slug is still flagged; the non-excluded slug is cleared.
    [[ "$output" == *$'\t'"$SLUG"$'\t'"phase-1"$'\t'"REPAIRABLE"* ]]

    run "$BREW_BASH" "$SWEEP" --status all
    [ "$status" -eq 1 ]
    [[ "$output" == *$'\t'"$SLUG"$'\t'"phase-1"$'\t'"REPAIRABLE"* ]]
    [[ "$output" != *$'\t'"$other_slug"$'\t'* ]]
    teardown_repo
}

@test "--exclude-slug requires a slug argument" {
    run "$BREW_BASH" "$SWEEP" --exclude-slug
    [ "$status" -ne 0 ]
}
