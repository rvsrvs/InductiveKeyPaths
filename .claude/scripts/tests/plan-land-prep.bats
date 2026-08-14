#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/plan-land-prep.sh and the hardened plan-log.sh anchor
# (Plan 2026-07-29-scripted-master-safe-pr-landing-and-bot-commit-identity, Phase 3).
#
# The properties Phase 3 requires, as executable fixtures:
#
#   PROSPECTIVE — the prospective version = max origin tag + the plan's declared
#                 `> **Release:**` bump, computed on the branch (via next-version.sh).
#   INDEX_DEFERRED — land-prep never mutates plans/INDEX.md (Plan
#                 2026-07-30-index-master-only-land-fill D1/D8; bugs 40837a2/cf0d897).
#   IDEMPOTENT  — a second --no-squash run leaves the plan file unchanged (the
#                 Landed: stamp stays single/correct); INDEX stays byte-identical.
#   ANCHOR      — the hardened plan-log.sh anchor matches the `Plan (short title) ·
#                 Phase N` commit-subject form (the silent 0-commit no-op fix), and
#                 still rejects an unrelated plan's slug.
#
# Fully hermetic: each test builds a throwaway git repo whose .claude/{scripts,skills}
# are symlinked to the real tree (so the scripts resolve their siblings) and whose
# plans/ + tags are the fixture's own. A `git` PATH shim makes push/fetch local
# no-ops. No git-bug is needed — the plan stays SOURCE=file (un-imported), which is
# exactly the land path this plan targets.

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    SLUG="2026-07-30-a-fixture-landing-plan"
    OTHER="2026-07-01-an-earlier-plan"
    PREP="$ROOT/.claude/scripts/plan-land-prep.sh"
    LOG="$ROOT/.claude/skills/plan-archive/scripts/plan-log.sh"
}

# A hermetic repo: real .claude tree symlinked in, fixture plans/ + git-bug-free
# store, a git shim that no-ops push/fetch. origin/master carries one base commit
# tagged $BASE_TAG so next-version.sh has a max tag to bump.
setup_repo() {
    TMP="$(mktemp -d)"
    OLD_PWD="$PWD"
    OLD_PATH="$PATH"
    REAL_GIT="$(command -v git)"
    BASE_TAG="0.3.10"

    "$REAL_GIT" init -q "$TMP"
    "$REAL_GIT" -C "$TMP" config user.email t@t.local
    "$REAL_GIT" -C "$TMP" config user.name "Test Suite"
    "$REAL_GIT" -C "$TMP" config commit.gpgsign false

    mkdir -p "$TMP/.claude" "$TMP/plans"
    ln -s "$ROOT/.claude/scripts" "$TMP/.claude/scripts"
    ln -s "$ROOT/.claude/skills" "$TMP/.claude/skills"

    # Base commit on master, tagged so next-version.sh sees a max tag.
    echo base >"$TMP/base.txt"
    "$REAL_GIT" -C "$TMP" add base.txt
    "$REAL_GIT" -C "$TMP" commit -q -m base
    "$REAL_GIT" -C "$TMP" branch -M master
    "$REAL_GIT" -C "$TMP" tag "$BASE_TAG"
    # A local `origin/master` ref so --base origin/master resolves without a remote.
    "$REAL_GIT" -C "$TMP" update-ref refs/remotes/origin/master master

    # A git shim that no-ops network verbs; everything else is the real git.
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
    unset TMP OLD_PWD OLD_PATH REAL_GIT BASE_TAG
}

# write_plan <slug> <release-kind> — a minimal plan file with a Release header and
# a single final phase.
write_plan() {
    cat >"$TMP/plans/$1.md" <<MD
# $1 fixture

> **Release:** $2
> **Landed:** _assigned at land_

---

## Phase 0 — Only

### Goal

Only phase.

### Checklist

- [x] done
MD
}

# write_index — an INDEX with the landing plan's row plus a couple of OTHER,
# already-complete rows, to prove the additive edit drops none of them.
write_index() {
    cat >"$TMP/plans/INDEX.md" <<MD
# InductiveKeyPath — Plans Index

| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [$OTHER]($OTHER.md) | An earlier plan | 0.1.0 | complete | [0.1.0](https://example/tag/0.1.0) |
| [2026-07-05-second-plan](2026-07-05-second-plan.md) | Second plan | 0.2.0 | complete | [0.2.0](https://example/tag/0.2.0) |
| [$SLUG]($SLUG.md) | A fixture landing plan | — (pending) | planned | — (pending) |
MD
}

# make_phase_commit <short-title-slug> <phase-n> — a real phase commit whose
# subject uses the SHORT-TITLE form `Plan <short> · Phase N — …` that the hardened
# anchor must catch.
make_phase_commit() {
    local short="$1" n="$2"
    echo "phase-$n" >"$TMP/phase-$n.txt"
    git -C "$TMP" add "phase-$n.txt"
    git -C "$TMP" commit -q -m "Plan $short · Phase $n — work $n"
}

# =========================================================================
# PROSPECTIVE — version computed from max origin tag + declared bump
# =========================================================================

@test "prospective version = max tag + declared patch bump" {
    setup_repo
    write_plan "$SLUG" patch
    write_index
    run "$BREW_BASH" "$PREP" --plan "$SLUG" --final-phase 0 --no-squash
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"RELEASE=patch"* ]]
    [[ "$output" == *"PROSPECTIVE_VERSION=0.3.11"* ]]   # 0.3.10 + patch
}

@test "prospective version honours a minor bump" {
    setup_repo
    write_plan "$SLUG" minor
    write_index
    run "$BREW_BASH" "$PREP" --plan "$SLUG" --final-phase 0 --no-squash
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"PROSPECTIVE_VERSION=0.4.0"* ]]    # 0.3.10 + minor
}

@test "--current overrides the detected max tag (deterministic)" {
    setup_repo
    write_plan "$SLUG" patch
    write_index
    run "$BREW_BASH" "$PREP" --plan "$SLUG" --final-phase 0 --no-squash --current 0.5.9
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"PROSPECTIVE_VERSION=0.5.10"* ]]
}

@test "missing --plan / --final-phase → usage exit 1" {
    setup_repo
    run "$BREW_BASH" "$PREP" --final-phase 0
    st1=$status
    run "$BREW_BASH" "$PREP" --plan "$SLUG"
    st2=$status
    teardown_repo
    [ "$st1" -eq 1 ]
    [ "$st2" -eq 1 ]
}

# =========================================================================
# INDEX_DEFERRED — land-prep never mutates INDEX (D1/D8; 40837a2 / cf0d897)
# =========================================================================

@test "INDEX is byte-untouched and INDEX_DEFERRED=true after land-prep" {
    setup_repo
    write_plan "$SLUG" patch
    write_index
    before_index="$(cat "$TMP/plans/INDEX.md")"

    run "$BREW_BASH" "$PREP" --plan "$SLUG" --final-phase 0 --no-squash
    st=$status
    after_index="$(cat "$TMP/plans/INDEX.md")"
    teardown_repo

    [ "$st" -eq 0 ]
    [[ "$output" == *"INDEX_DEFERRED=true"* ]]
    [[ "$output" != *"INDEX_ROW_FILLED="* ]]
    [ "$before_index" = "$after_index" ]
}

@test "succeeds when the plan has no INDEX row (INDEX not required on branch)" {
    setup_repo
    write_plan "$SLUG" patch
    # INDEX with ONLY the other rows — no row for the landing plan.
    cat >"$TMP/plans/INDEX.md" <<MD
# InductiveKeyPath — Plans Index

| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [$OTHER]($OTHER.md) | An earlier plan | 0.1.0 | complete | [0.1.0](https://example/tag/0.1.0) |
MD
    before_index="$(cat "$TMP/plans/INDEX.md")"
    run "$BREW_BASH" "$PREP" --plan "$SLUG" --final-phase 0 --no-squash
    after_index="$(cat "$TMP/plans/INDEX.md")"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"INDEX_DEFERRED=true"* ]]
    [ "$before_index" = "$after_index" ]
}

@test "succeeds when plans/INDEX.md is absent" {
    setup_repo
    write_plan "$SLUG" patch
    rm -f "$TMP/plans/INDEX.md"
    run "$BREW_BASH" "$PREP" --plan "$SLUG" --final-phase 0 --no-squash
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"PROSPECTIVE_VERSION=0.3.11"* ]]
    [[ "$output" == *"INDEX_DEFERRED=true"* ]]
}

# =========================================================================
# IDEMPOTENT — a second --no-squash run changes nothing
# =========================================================================

@test "re-run is idempotent: plan file + INDEX unchanged the second time" {
    setup_repo
    write_plan "$SLUG" patch
    write_index
    "$BREW_BASH" "$PREP" --plan "$SLUG" --final-phase 0 --no-squash >/dev/null
    plan_after1="$(cat "$TMP/plans/$SLUG.md")"
    index_after1="$(cat "$TMP/plans/INDEX.md")"
    "$BREW_BASH" "$PREP" --plan "$SLUG" --final-phase 0 --no-squash >/dev/null
    plan_after2="$(cat "$TMP/plans/$SLUG.md")"
    index_after2="$(cat "$TMP/plans/INDEX.md")"
    # exactly one Landed line, carrying the prospective version
    landed_count="$(grep -c '^> \*\*Landed:\*\* 0.3.11' "$TMP/plans/$SLUG.md")"
    teardown_repo
    [ "$plan_after1" = "$plan_after2" ]
    [ "$index_after1" = "$index_after2" ]
    [ "$landed_count" -eq 1 ]
}

# =========================================================================
# SQUASH — the default path collapses the branch to one reviewable commit
# =========================================================================

@test "default run squashes the branch to a single commit above origin/master" {
    setup_repo
    write_plan "$SLUG" patch
    write_index
    make_phase_commit "2026-07-30-a-fixture" 0
    make_phase_commit "2026-07-30-a-fixture-landing" 1
    before="$(git -C "$TMP" log --oneline origin/master..HEAD | wc -l | tr -d ' ')"
    run "$BREW_BASH" "$PREP" --plan "$SLUG" --final-phase 0
    after="$(git -C "$TMP" log --oneline origin/master..HEAD | wc -l | tr -d ' ')"
    subject="$(git -C "$TMP" log -1 --format=%s)"
    # No TRACKED file is left modified/staged after the squash (the fixture's own
    # untracked scaffolding — the .claude symlinks and bin/ shim — is ignored via
    # -uno; the invariant is that plan-land-prep leaves no pending tracked change).
    dirty_tracked="$(git -C "$TMP" status --porcelain -uno)"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"SQUASHED=true"* ]]
    [ "$before" -ge 2 ]        # phase commits present before
    [ "$after" -eq 1 ]         # collapsed to exactly one
    [[ "$subject" == "Plan $SLUG · Phase 0 — land 0.3.11" ]]
    [ -z "$dirty_tracked" ]    # squash folds every edit in; no pending tracked change
}

@test "squash is re-runnable: a second default run stays at one commit" {
    setup_repo
    write_plan "$SLUG" patch
    write_index
    make_phase_commit "2026-07-30-a-fixture" 0
    "$BREW_BASH" "$PREP" --plan "$SLUG" --final-phase 0 >/dev/null
    run "$BREW_BASH" "$PREP" --plan "$SLUG" --final-phase 0
    after="$(git -C "$TMP" log --oneline origin/master..HEAD | wc -l | tr -d ' ')"
    teardown_repo
    [ "$status" -eq 0 ]
    [ "$after" -eq 1 ]
}

# =========================================================================
# ANCHOR — the hardened plan-log.sh matches `Plan (short title) · Phase N`
# =========================================================================

@test "plan-log matches the short-title 'Plan <short> · Phase N' subject form" {
    setup_repo
    write_plan "$SLUG" patch
    # commit subjects use a SHORT TITLE — a prefix of the full slug — not the slug.
    make_phase_commit "2026-07-30-a-fixture" 0
    make_phase_commit "2026-07-30-a-fixture-landing" 1
    run "$BREW_BASH" "$LOG" "$SLUG" --base origin/master
    hist="$(grep -c '^## Implementation History' "$TMP/plans/$SLUG.md" || true)"
    body="$(cat "$TMP/plans/$SLUG.md")"
    teardown_repo
    [ "$status" -eq 0 ]
    [[ "$output" == *"Appended Implementation History"* ]]
    [ "$hist" -eq 1 ]
    # both short-title phase commits captured
    [[ "$body" == *"Phase 0 — work 0"* ]]
    [[ "$body" == *"Phase 1 — work 1"* ]]
}

@test "plan-log rejects an unrelated plan's slug (prefix anchor)" {
    setup_repo
    write_plan "$SLUG" patch
    # A phase commit for a DIFFERENT plan whose slug is not a prefix of $SLUG.
    make_phase_commit "2026-08-15-unrelated-plan" 0
    run "$BREW_BASH" "$LOG" "$SLUG" --base origin/master
    body_has_history="$(grep -c '^## Implementation History' "$TMP/plans/$SLUG.md" || true)"
    teardown_repo
    [ "$status" -eq 0 ]
    # no matching commit → no history section appended (silent, not an error)
    [[ "$output" == *"No phase commits found"* ]]
    [ "$body_has_history" -eq 0 ]
}
