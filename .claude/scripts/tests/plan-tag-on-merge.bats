#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/plan-tag-on-merge.sh — the bot's post-merge land step
# (Plan 2026-07-29-scripted-master-safe-pr-landing-and-bot-commit-identity, Phase 5).
#
# The properties Phase 5 requires, as executable fixtures:
#
#   MERGED-GATE   — the script HALTs (exit 1) unless the PR reports state == MERGED;
#                   Claude never merges, so an OPEN PR is not tag-able (I2/D5).
#   ASSERT        — actual == prospective is asserted: a matching version tags
#                   cleanly (DRIFT=false, STATUS=tagged); a stale prospective takes
#                   the drift branch (DRIFT=true, STATUS=drift-correction, D6).
#   TAG-REF-ONLY  — every `git push` the script (via tag-release.sh) issues is a TAG
#                   ref push — never a branch push to master. A push shim records the
#                   full refspec of each push and the matrix asserts they are all
#                   tag refs.
#   DRIFT-CORR-PR — the post-merge drift path prepares a CORRECTION BRANCH and STOPs
#                   for a correction PR; it NEVER pushes master (D6).
#   CUTOVER-GUARD — Plan 2026-07-29-verified-git-bug-store-migration Phase 3, D6:
#                   the land-time cutover is best-effort NON-BLOCKING. A cutover
#                   TIMEOUT (git-bug 0.10.1 hang, 6aacd5b) or FAILURE is a logged
#                   warning — the tag ref is already pushed and the tag step still
#                   succeeds (STATUS=tagged, exit 0). A `timeout` PATH shim drives
#                   the guard deterministically without touching git-bug.
#
# Hermetic, mirroring plan-land-prep.bats: a throwaway git repo whose
# .claude/{scripts,skills} are symlinked to the real tree; a `git` PATH shim that
# no-ops fetch and RECORDS every push refspec (so tag-ref-only is checkable) while
# letting `git tag`/checkout run for real; a `gh` PATH shim that returns a scripted
# PR state+mergeCommit JSON. No git-bug needed (--no-cutover keeps the store out).

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    SLUG="2026-07-30-a-fixture-landing-plan"
    TAGSCRIPT="$ROOT/.claude/scripts/plan-tag-on-merge.sh"
}

# setup_repo — a hermetic repo with a base commit on master tagged $BASE_TAG so
# next-version.sh has a max tag to bump, plus git/gh shims. $PUSH_LOG records every
# push refspec; $GH_STATE / $GH_MERGE drive the gh shim's PR verdict.
setup_repo() {
    TMP="$(mktemp -d)"
    OLD_PWD="$PWD"
    OLD_PATH="$PATH"
    REAL_GIT="$(command -v git)"
    BASE_TAG="0.3.10"
    PUSH_LOG="$TMP/push.log"
    : >"$PUSH_LOG"

    "$REAL_GIT" init -q "$TMP"
    "$REAL_GIT" -C "$TMP" config user.email t@t.local
    "$REAL_GIT" -C "$TMP" config user.name "Test Suite"
    "$REAL_GIT" -C "$TMP" config commit.gpgsign false

    mkdir -p "$TMP/.claude" "$TMP/plans"
    ln -s "$ROOT/.claude/scripts" "$TMP/.claude/scripts"
    ln -s "$ROOT/.claude/skills" "$TMP/.claude/skills"

    echo base >"$TMP/base.txt"
    "$REAL_GIT" -C "$TMP" add base.txt
    "$REAL_GIT" -C "$TMP" commit -q -m base
    "$REAL_GIT" -C "$TMP" branch -M master
    "$REAL_GIT" -C "$TMP" tag "$BASE_TAG"
    "$REAL_GIT" -C "$TMP" update-ref refs/remotes/origin/master master
    # A distinct "merge commit" on master to tag (what gh reports as mergeCommit).
    echo merged >"$TMP/merged.txt"
    "$REAL_GIT" -C "$TMP" add merged.txt
    "$REAL_GIT" -C "$TMP" commit -q -m "squash merge of the fixture plan"
    MERGE_SHA="$("$REAL_GIT" -C "$TMP" rev-parse HEAD)"
    # origin/master must include the merge commit so the Phase 4 post-tag
    # ancestry assertion (merge-base --is-ancestor <tag> origin/master) holds —
    # after a real squash-merge, origin/master is at (or ahead of) MERGE_SHA.
    "$REAL_GIT" -C "$TMP" update-ref refs/remotes/origin/master "$MERGE_SHA"
    # A worktree-like branch to run from, so the script has a symbolic HEAD to restore.
    "$REAL_GIT" -C "$TMP" checkout -q -b wt/fixture

    # git shim: no-op fetch; RECORD push refspecs (and no-op the network); else real.
    mkdir "$TMP/bin"
    cat >"$TMP/bin/git" <<SHIM
#!/usr/bin/env bash
if [[ "\$1" == fetch ]]; then exit 0; fi
if [[ "\$1" == push ]]; then
  # record everything after 'push' (flags + remote + refspec) verbatim.
  shift
  printf '%s\n' "\$*" >>"$PUSH_LOG"
  exit 0
fi
exec "$REAL_GIT" "\$@"
SHIM
    chmod +x "$TMP/bin/git"

    # gh shim: `gh pr view --json state,mergeCommit` → scripted JSON from env.
    GH_STATE="MERGED"
    GH_MERGE="$MERGE_SHA"
    cat >"$TMP/bin/gh" <<'SHIM'
#!/usr/bin/env bash
if [[ "$1" == pr && "$2" == view ]]; then
  jq -cn --arg s "${GH_STATE:-MERGED}" --arg m "${GH_MERGE:-}" \
    '{state:$s, mergeCommit:($m|if .=="" then null else {oid:.} end)}'
  exit 0
fi
exit 0
SHIM
    chmod +x "$TMP/bin/gh"

    # timeout shim: drives the land-time cutover guard (D6) deterministically. When
    # $FAKE_TIMEOUT_RC is set the shim returns THAT code WITHOUT running the wrapped
    # command — so FAKE_TIMEOUT_RC=124 simulates a git-bug hang expiring the timeout,
    # and any other non-zero simulates a cutover failure — with no git-bug touched.
    # When unset it transparently drops the `timeout SECS` prefix and runs the
    # command for real. A gtimeout copy covers land_timeout_bin's fallback.
    cat >"$TMP/bin/timeout" <<'SHIM'
#!/usr/bin/env bash
if [[ -n "${FAKE_TIMEOUT_RC:-}" ]]; then exit "$FAKE_TIMEOUT_RC"; fi
shift            # drop the SECS argument
exec "$@"
SHIM
    chmod +x "$TMP/bin/timeout"
    cp "$TMP/bin/timeout" "$TMP/bin/gtimeout"

    PATH="$TMP/bin:$OLD_PATH"
    export GH_STATE GH_MERGE
    cd "$TMP" || return 1
}

teardown_repo() {
    cd "$OLD_PWD" || return 1
    PATH="$OLD_PATH"
    rm -rf "$TMP"
    unset TMP OLD_PWD OLD_PATH REAL_GIT BASE_TAG PUSH_LOG MERGE_SHA GH_STATE GH_MERGE FAKE_TIMEOUT_RC
}

write_plan() {
    cat >"$TMP/plans/$1.md" <<MD
# $1 fixture

A fixture landing plan for the post-merge tag step.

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

# every recorded push must be a tag ref (bare X.Y.Z or refs/tags/*), never a branch.
assert_all_pushes_are_tag_refs() {
    [ -s "$PUSH_LOG" ]   # at least one push happened
    local line
    while IFS= read -r line; do
        [[ "$line" == *"refs/tags/"* || "$line" =~ (^|[[:space:]])[0-9]+\.[0-9]+\.[0-9]+([[:space:]]|$) ]] || {
            echo "non-tag push recorded: '$line'" >&2
            return 1
        }
        [[ "$line" != *master* ]] || {
            echo "master push recorded: '$line'" >&2
            return 1
        }
    done <"$PUSH_LOG"
}

# =========================================================================
# MERGED-GATE — an un-merged PR is not tag-able (I2/D5)
# =========================================================================

@test "HALTs when the PR is not merged (state=OPEN)" {
    setup_repo
    write_plan "$SLUG" patch
    GH_STATE="OPEN" GH_MERGE=""
    export GH_STATE GH_MERGE
    run "$BREW_BASH" "$TAGSCRIPT" --plan "$SLUG" --prospective 0.3.11 --no-cutover --no-index-fill
    push_count="$(wc -l <"$PUSH_LOG" | tr -d ' ')"
    teardown_repo
    [ "$status" -eq 1 ]
    [[ "$output" == *"not merged"* ]]
    [ "$push_count" -eq 0 ]   # nothing pushed on a non-merged PR
}

@test "HALTs on missing --plan / --prospective" {
    setup_repo
    write_plan "$SLUG" patch
    run "$BREW_BASH" "$TAGSCRIPT" --prospective 0.3.11
    st1=$status
    run "$BREW_BASH" "$TAGSCRIPT" --plan "$SLUG"
    st2=$status
    teardown_repo
    [ "$st1" -eq 1 ]
    [ "$st2" -eq 1 ]
}

# =========================================================================
# MERGE-COMMIT-PRESENT — the merge commit must be locally available or HALT
# (regression: an unfetched mergeCommit must never fall through to tag the
#  branch tip — the `set -e`-is-neutralized-in-`||` footgun inside tag_actual)
# =========================================================================

@test "HALTs when the merge commit is not available locally (never tags the branch tip)" {
    setup_repo
    write_plan "$SLUG" patch
    # gh reports a mergeCommit SHA absent from this repo, and the fetch shim is a
    # no-op — so the object can never become present. The script must HALT rather
    # than fall through and tag HEAD (the branch tip).
    GH_MERGE="deadbeefdeadbeefdeadbeefdeadbeefdeadbeef"
    export GH_MERGE
    run "$BREW_BASH" "$TAGSCRIPT" --plan "$SLUG" --prospective 0.3.11 --no-cutover --no-index-fill
    push_count="$(wc -l <"$PUSH_LOG" | tr -d ' ')"
    stray_tag="$("$REAL_GIT" -C "$TMP" tag --list 0.3.11 | wc -l | tr -d ' ')"
    teardown_repo
    [ "$status" -eq 1 ]
    [[ "$output" == *"not available locally"* ]]
    [ "$push_count" -eq 0 ]   # nothing pushed
    [ "$stray_tag" -eq 0 ]    # and crucially, no tag on the wrong commit
}

# =========================================================================
# ASSERT + TAG-REF-ONLY — matching version tags the merge commit, tag ref only
# =========================================================================

@test "actual == prospective: tags the merge commit, DRIFT=false, tag-ref push only" {
    setup_repo
    write_plan "$SLUG" patch
    run "$BREW_BASH" "$TAGSCRIPT" --plan "$SLUG" --prospective 0.3.11 --no-cutover --no-index-fill
    st=$status
    out="$output"   # save before the second `run` overwrites $output
    # the tag was created on the merge commit
    tag_on_merge="$("$REAL_GIT" -C "$TMP" tag --points-at "$MERGE_SHA" | grep -c '^0.3.11$' || true)"
    run assert_all_pushes_are_tag_refs
    push_ok=$status
    teardown_repo
    [ "$st" -eq 0 ]
    [[ "$out" == *"ACTUAL_VERSION=0.3.11"* ]]
    [[ "$out" == *"DRIFT=false"* ]]
    [[ "$out" == *"TAGGED=0.3.11"* ]]
    [[ "$out" == *"STATUS=tagged"* ]]
    # Post-tag plan-bug finish-land always reports a PLAN_BUG_CLOSE_* line (60ad96f);
    # hermetic fixtures typically SKIP (no plan-bug) without failing the land.
    [[ "$out" == *"PLAN_BUG_CLOSE"* ]]
    [ "$tag_on_merge" -eq 1 ]
    [ "$push_ok" -eq 0 ]
}

@test "the annotated tag carries the plan: trailer (tag->plan binding)" {
    setup_repo
    write_plan "$SLUG" patch
    "$BREW_BASH" "$TAGSCRIPT" --plan "$SLUG" --prospective 0.3.11 --no-cutover --no-index-fill >/dev/null
    trailer="$("$REAL_GIT" -C "$TMP" cat-file -p 0.3.11 | grep -c "^plan: $SLUG$" || true)"
    teardown_repo
    [ "$trailer" -eq 1 ]
}

# =========================================================================
# DRIFT-CORR-PR — stale prospective → correction branch, never a master push (D6)
# =========================================================================

@test "actual != prospective: DRIFT=true, prepares a correction branch, no master push" {
    setup_repo
    write_plan "$SLUG" patch
    # prospective is stale (a parallel plan-final bumped past it): actual = 0.3.11
    # but the squash baked 0.3.10 (< actual). The drift path must engage.
    run "$BREW_BASH" "$TAGSCRIPT" --plan "$SLUG" --prospective 0.3.10 --no-cutover --no-index-fill
    st=$status
    out="$output"   # save before the second `run` overwrites $output
    correction_exists="$("$REAL_GIT" -C "$TMP" branch --list 'correction/*' | wc -l | tr -d ' ')"
    run assert_all_pushes_are_tag_refs
    push_ok=$status
    teardown_repo
    [ "$st" -eq 0 ]
    [[ "$out" == *"DRIFT=true"* ]]
    [[ "$out" == *"STATUS=drift-correction"* ]]
    [[ "$out" == *"CORRECTION_BRANCH=correction/${SLUG}-0.3.11"* ]]
    [ "$correction_exists" -eq 1 ]
    [ "$push_ok" -eq 0 ]   # even on drift, only tag refs were pushed — never master
}

@test "drift path still tags the ACTUAL version on the merge commit" {
    setup_repo
    write_plan "$SLUG" patch
    "$BREW_BASH" "$TAGSCRIPT" --plan "$SLUG" --prospective 0.3.10 --no-cutover --no-index-fill >/dev/null
    tag_on_merge="$("$REAL_GIT" -C "$TMP" tag --points-at "$MERGE_SHA" | grep -c '^0.3.11$' || true)"
    teardown_repo
    [ "$tag_on_merge" -eq 1 ]
}

# =========================================================================
# CUTOVER-GUARD — a land-time cutover timeout/failure never fails the tag step (D6)
# =========================================================================

@test "land-time cutover TIMEOUT does not fail the tag step (tag ref pushed, warning logged)" {
    setup_repo
    write_plan "$SLUG" patch
    # run WITHOUT --no-cutover so the guarded cutover path executes; the timeout shim
    # simulates a git-bug hang expiring the per-cutover timeout (124).
    FAKE_TIMEOUT_RC=124
    export FAKE_TIMEOUT_RC
    run "$BREW_BASH" "$TAGSCRIPT" --plan "$SLUG" --prospective 0.3.11 --no-index-fill
    st=$status
    out="$output"
    tag_on_merge="$("$REAL_GIT" -C "$TMP" tag --points-at "$MERGE_SHA" | grep -c '^0.3.11$' || true)"
    teardown_repo
    [ "$st" -eq 0 ]                              # the tag step SUCCEEDS despite the hang
    [[ "$out" == *"STATUS=tagged"* ]]
    [[ "$out" == *"single-plan import failed"* ]]
    [[ "$out" == *"(rc=124)"* ]]
    [ "$tag_on_merge" -eq 1 ]                    # the tag ref was pushed FIRST
}

@test "land-time cutover FAILURE does not fail the tag step (non-124 non-zero)" {
    setup_repo
    write_plan "$SLUG" patch
    FAKE_TIMEOUT_RC=3                            # a cutover error (e.g. round-trip drift)
    export FAKE_TIMEOUT_RC
    run "$BREW_BASH" "$TAGSCRIPT" --plan "$SLUG" --prospective 0.3.11 --no-index-fill
    st=$status
    out="$output"
    teardown_repo
    [ "$st" -eq 0 ]
    [[ "$out" == *"STATUS=tagged"* ]]
    [[ "$out" == *"single-plan import failed"* ]]
    [[ "$out" == *"(rc=3)"* ]]
}

# =========================================================================
# POST-TAG ASSERTION — tag == MERGE_COMMIT ∧ ancestor of origin/master
# (Plan 2026-07-30-land-path-hardening Phase 4 / D4 / 14a41a0)
# =========================================================================

@test "post-tag assertion: tag on merge commit that is ancestor of origin/master → pass" {
    setup_repo
    write_plan "$SLUG" patch
    run "$BREW_BASH" "$TAGSCRIPT" --plan "$SLUG" --prospective 0.3.11 --no-cutover --no-index-fill
    st=$status
    out="$output"
    # tag identity: points at MERGE_SHA (capture both before teardown unsets them)
    expected_merge="$MERGE_SHA"
    tag_sha="$("$REAL_GIT" -C "$TMP" rev-list -n1 0.3.11 2>/dev/null || true)"
    teardown_repo
    [ "$st" -eq 0 ]
    [[ "$out" == *"STATUS=tagged"* ]]
    [ "$tag_sha" = "$expected_merge" ]
}

@test "tags the squash merge commit, not the pre-squash PR branch tip (14a41a0)" {
    # Simulate post-merge geometry: origin/master holds the squash-merge commit
    # (MERGE_SHA); the worktree branch has advanced (or still sits) on a DIFFERENT
    # tip — the pre-squash PR commit. Tagging HEAD would mark the wrong object;
    # tag_actual must tag MERGE_SHA via --commit without moving HEAD.
    setup_repo
    write_plan "$SLUG" patch
    branch_tip_before="$("$REAL_GIT" -C "$TMP" rev-parse HEAD)"
    # Advance the worktree branch so HEAD != MERGE_SHA (the "pre-squash tip"
    # relative to the reported merge commit).
    echo pre-squash-tip >"$TMP/tip.txt"
    "$REAL_GIT" -C "$TMP" add tip.txt
    "$REAL_GIT" -C "$TMP" commit -q -m "pre-squash PR branch tip (must NOT receive the tag)"
    tip_sha="$("$REAL_GIT" -C "$TMP" rev-parse HEAD)"
    [[ "$tip_sha" != "$MERGE_SHA" ]]
    # Stay on wt/fixture at tip_sha; gh still reports MERGE_SHA as mergeCommit.
    run "$BREW_BASH" "$TAGSCRIPT" --plan "$SLUG" --prospective 0.3.11 --no-cutover --no-index-fill
    st=$status
    out="$output"
    tag_sha="$("$REAL_GIT" -C "$TMP" rev-list -n1 0.3.11 2>/dev/null || true)"
    head_after="$("$REAL_GIT" -C "$TMP" rev-parse HEAD)"
    branch_after="$("$REAL_GIT" -C "$TMP" branch --show-current)"
    expected_merge="$MERGE_SHA"
    teardown_repo
    [ "$st" -eq 0 ]
    [[ "$out" == *"STATUS=tagged"* ]]
    [ "$tag_sha" = "$expected_merge" ]
    [ "$tag_sha" != "$tip_sha" ]
    # Worktree must not have been detached or rebased onto the merge commit.
    [ "$head_after" = "$tip_sha" ]
    [ "$branch_after" = "wt/fixture" ]
    # Silence unused in case shellcheck on bats is picky
    : "$branch_tip_before"
}

# =========================================================================
# INDEX-FILL-DEFAULT — INDEX fill is ON by default (bug 4215a6ee regression guard)
# Without --no-index-fill the script must NOT emit INDEX_FILL=skipped.
# This test would FAIL on the unfixed code (DO_INDEX_FILL=false default) because the
# old default always produced INDEX_FILL=skipped without --index-fill.
# =========================================================================

@test "INDEX fill runs by default (no --no-index-fill flag): INDEX_FILL must not be skipped" {
    setup_repo
    write_plan "$SLUG" patch
    # No --index-fill or --no-index-fill flag — the default must be ON (bug 4215a6ee).
    # Use --no-cutover to keep the git-bug store out; let the fill attempt run.
    # plan-index-fill-on-land.sh will try to push/open a PR but the gh shim and git
    # push shim make it best-effort (fills locally, may emit INDEX_FILL=branched or warn).
    run "$BREW_BASH" "$TAGSCRIPT" --plan "$SLUG" --prospective 0.3.11 --no-cutover
    st=$status
    out="$output"
    teardown_repo
    [ "$st" -eq 0 ]
    [[ "$out" == *"STATUS=tagged"* ]]
    # The key regression guard: with the old DO_INDEX_FILL=false default, this line
    # would be INDEX_FILL=skipped. After the fix it must be anything except skipped.
    [[ "$out" != *"INDEX_FILL=skipped"* ]]
}

@test "post-tag assertion: orphaned merge commit (not ancestor of origin/master) → HALT" {
    setup_repo
    write_plan "$SLUG" patch
    # Build an orphaned tip: a commit off origin/master that gh will report as the
    # mergeCommit. origin/master stays at the real squash-merge; the orphan is not
    # an ancestor of origin/master, so the post-tag ancestry assertion must HALT
    # and leave no release tag.
    "$REAL_GIT" -C "$TMP" checkout -q --detach "$MERGE_SHA"
    "$REAL_GIT" -C "$TMP" checkout -q -b orphaned
    echo orphaned >"$TMP/orphaned.txt"
    "$REAL_GIT" -C "$TMP" add orphaned.txt
    "$REAL_GIT" -C "$TMP" commit -q -m "orphaned branch tip (not on master)"
    ORPHAN_SHA="$("$REAL_GIT" -C "$TMP" rev-parse HEAD)"
    "$REAL_GIT" -C "$TMP" checkout -q wt/fixture
    GH_MERGE="$ORPHAN_SHA"
    export GH_MERGE
    run "$BREW_BASH" "$TAGSCRIPT" --plan "$SLUG" --prospective 0.3.11 --no-cutover --no-index-fill
    st=$status
    out="$output"
    # push may have been attempted by tag-release before the post-assert rolled it
    # back; the local tag must not survive, and STATUS=tagged must not be reported.
    stray_tag="$("$REAL_GIT" -C "$TMP" tag --list 0.3.11 | wc -l | tr -d ' ')"
    teardown_repo
    [ "$st" -eq 1 ]
    [[ "$out" == *"post-tag assertion FAILED"* ]]
    [[ "$out" == *"not an ancestor"* ]]
    [[ "$out" != *"STATUS=tagged"* ]]
    [ "$stray_tag" -eq 0 ]
}

# =========================================================================
# Wave-2 coverage holes — usage-line --current / --no-plan / --release
# =========================================================================

@test "--current overrides max tag so ACTUAL is the bump from that version" {
    setup_repo
    write_plan "$SLUG" patch
    # Repo max tag is 0.3.10 (would yield 0.3.11). --current 1.2.3 + patch → 1.2.4.
    # --current is forwarded only to next-version.sh for the drift assertion.
    run "$BREW_BASH" "$TAGSCRIPT" --plan "$SLUG" --prospective 1.2.4 --current 1.2.3 --no-cutover --no-index-fill
    st=$status
    out="$output"
    teardown_repo
    [ "$st" -eq 0 ]
    [[ "$out" == *"ACTUAL_VERSION=1.2.4"* ]]
    [[ "$out" == *"DRIFT=false"* ]]
    [[ "$out" == *"STATUS=tagged"* ]]
}

@test "--release overrides the plan header bump kind" {
    setup_repo
    write_plan "$SLUG" patch
    # Plan header is patch (0.3.11); --release minor from 0.3.10 → 0.4.0.
    run "$BREW_BASH" "$TAGSCRIPT" --plan "$SLUG" --prospective 0.4.0 --release minor --no-cutover --no-index-fill
    st=$status
    out="$output"
    tag_on_merge="$("$REAL_GIT" -C "$TMP" tag --points-at "$MERGE_SHA" | grep -c '^0.4.0$' || true)"
    teardown_repo
    [ "$st" -eq 0 ]
    [[ "$out" == *"ACTUAL_VERSION=0.4.0"* ]]
    [[ "$out" == *"DRIFT=false"* ]]
    [[ "$out" == *"TAGGED=0.4.0"* ]]
    [ "$tag_on_merge" -eq 1 ]
}

@test "--no-plan --release tags without a plan file and emits NO_PLAN=true" {
    setup_repo
    run "$BREW_BASH" "$TAGSCRIPT" --no-plan --release patch --prospective 0.3.11 --no-cutover --no-index-fill
    st=$status
    out="$output"
    trailer="$("$REAL_GIT" -C "$TMP" cat-file -p 0.3.11 | grep -c '^plan: none$' || true)"
    teardown_repo
    [ "$st" -eq 0 ]
    [[ "$out" == *"NO_PLAN=true"* ]]
    [[ "$out" == *"PLAN_LABEL=none"* ]]
    [[ "$out" == *"STATUS=tagged"* ]]
    [[ "$out" == *"INDEX_FILL=skipped"* ]]
    [ "$trailer" -eq 1 ]
}

@test "--no-plan without --release HALTs" {
    setup_repo
    run "$BREW_BASH" "$TAGSCRIPT" --no-plan --prospective 0.3.11 --no-cutover
    st=$status
    teardown_repo
    [ "$st" -eq 1 ]
}

@test "--plan and --no-plan are mutually exclusive" {
    setup_repo
    write_plan "$SLUG" patch
    run "$BREW_BASH" "$TAGSCRIPT" --plan "$SLUG" --no-plan --release patch --prospective 0.3.11 --no-cutover
    st=$status
    teardown_repo
    [ "$st" -eq 1 ]
}

# =========================================================================
# Wiki archive helpers (copy + commit/push on a fake wiki worktree)
# =========================================================================

_ptm_source_wiki_lib() {
    REPO="${REPO:-$(git rev-parse --show-toplevel)}"
    export REPO PROJECT_ROOT="${PROJECT_ROOT:-$BATS_TEST_TMPDIR}"
    # shellcheck disable=SC1091
    source "$ROOT/.claude/scripts/lib/plan-tag-on-merge-wiki-lib.sh"
}

@test "wiki_copy_landed_plan copies the plan and a referenced spec" {
    _ptm_source_wiki_lib
    local work
    work="$(mktemp -d)"
    REPO="$work"
    WIKI_ROOT="$work/wiki"
    mkdir -p "$work/plans" "$work/docs/specs" "$WIKI_ROOT"
    cat >"$work/plans/2026-08-14-wiki-archive-fixture.md" <<'MD'
# Wiki archive fixture
See docs/specs/2026-08-14-wiki-archive-fixture-design.md
MD
    echo spec >"$work/docs/specs/2026-08-14-wiki-archive-fixture-design.md"
    wiki_copy_landed_plan "2026-08-14-wiki-archive-fixture"
    [ -f "$WIKI_ROOT/Reference/Plans/2026-08-14-wiki-archive-fixture.md" ]
    [ -f "$WIKI_ROOT/Reference/Specs/2026-08-14-wiki-archive-fixture-design.md" ]
    [ "$WIKI_SPEC_BASE" = "2026-08-14-wiki-archive-fixture-design.md" ]
    rm -rf "$work"
}

@test "wiki_copy_landed_plan fails when the plan file is missing" {
    _ptm_source_wiki_lib
    local work
    work="$(mktemp -d)"
    REPO="$work"
    WIKI_ROOT="$work/wiki"
    mkdir -p "$WIKI_ROOT"
    run wiki_copy_landed_plan "no-such-plan"
    rm -rf "$work"
    [ "$status" -eq 1 ]
}

@test "wiki_commit_archive commits and pushes to a local wiki-github remote" {
    _ptm_source_wiki_lib
    local work
    work="$(mktemp -d)"
    REPO="$work"
    WIKI_ROOT="$work/wiki"
    mkdir -p "$work/plans" "$WIKI_ROOT"
    echo '# landed' >"$work/plans/2026-08-14-wiki-push.md"
    git -C "$WIKI_ROOT" init -q
    git -C "$WIKI_ROOT" config user.email t@t.local
    git -C "$WIKI_ROOT" config user.name "Test Suite"
    git -C "$WIKI_ROOT" config commit.gpgsign false
    git -C "$WIKI_ROOT" checkout -q -b wt/wiki
    git -C "$work" init -q --bare "$work/wiki-remote.git"
    git -C "$WIKI_ROOT" remote add wiki-github "$work/wiki-remote.git"
    wiki_copy_landed_plan "2026-08-14-wiki-push"
    wiki_commit_archive "2026-08-14-wiki-push"
    git -C "$work/wiki-remote.git" rev-parse --verify master >/dev/null
    git -C "$WIKI_ROOT" log -1 --format=%s | grep -q 'Archive landed plan 2026-08-14-wiki-push'
    rm -rf "$work"
}

@test "wiki_archive_plan is a no-op when .worktrees/wiki is missing" {
    _ptm_source_wiki_lib
    local work
    work="$(mktemp -d)"
    git -C "$work" init -q
    REPO="$work"
    run wiki_archive_plan "anything"
    rm -rf "$work"
    [ "$status" -eq 0 ]
}
