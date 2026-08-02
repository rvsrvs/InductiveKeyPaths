#!/opt/homebrew/bin/bash
# when: the maintainer has told you a plan-final PR is merged and the bot must run its post-merge
#   land step — assert actual==prospective version, push the annotated tag ref (with `plan:`
#   trailer) on the master merge commit, then single-plan assert-first (full cutover migrate
#   is emergency-only). Never merges or pushes master.
# usage: plan-tag-on-merge.sh --plan <label> --prospective <X.Y.Z> [--release <kind>] [--pr <n|url>] [--current X.Y.Z] [--no-cutover] [--no-index-fill]
# approved: yes
set -euo pipefail
# plan-tag-on-merge.sh — the bot's post-merge land step (master-safe land, D5/D6).
#
# Part of Plan 2026-07-29-scripted-master-safe-pr-landing-and-bot-commit-identity,
# Phase 5. Runs AFTER the maintainer has squash-merged the plan-final PR. Claude
# never merges and never pushes `master`; its land responsibility ends at a
# merge-ready PR (gh-pr-merge is now review-gate + STOP). This script is what the
# bot runs WHEN TOLD the merge is done — it does not poll GitHub autonomously
# (design spec §6). It:
#
#   1. Verifies the PR is actually merged (`gh pr view --json state,mergeCommit`),
#      capturing the merge commit SHA on `master`.
#   2. Fetches, then recomputes the ACTUAL version = current max origin tag +
#      declared release bump (next-version.sh, the same computation
#      plan-land-prep.sh ran ON THE BRANCH to produce the prospective version).
#   3. ASSERTS actual == prospective (the version baked into the squash). If they
#      match, it pushes ONLY the annotated tag ref (tag-release.sh, retaining its
#      collision retry + `plan:` trailer) to the merge commit, then (unless
#      --no-cutover) runs D4 assert-first land: plan-assert-gitbug for the landing
#      plan; if clean, SKIP full plan-cutover migrate. Full migrate is emergency
#      repair only when the single plan does not assert SOURCE=gitbug (empty/
#      corrupt store recovery).
#   4. On drift (a parallel plan-final landed between prep and tag, so the baked
#      version is stale — D6 post-merge reconcile) it does NOT push `master`:
#      it prepares a correction branch carrying the corrected Landed:/INDEX edits
#      and STOPs for a correction PR, while still tagging the ACTUAL version so
#      the release is not lost.
#
# A tag ref targets refs/tags/*, never refs/heads/master, so the branch ruleset
# permits it without any `master` write (invariant I6). This script therefore
# pushes ONLY a tag ref (via tag-release.sh) — it never runs `git push` to a
# branch, and the D6 correction path opens a PR rather than pushing `master`.
#
# Usage:
#   plan-tag-on-merge.sh --plan <label> --prospective <X.Y.Z> [options]
#
#   --plan <label>         Plan label (date-slug or Dewey id). REQUIRED — resolved
#                          EXPLICITLY (no PR-title parse; I5), same as
#                          plan-land-prep.sh.
#   --prospective <X.Y.Z>  The version baked into the squash by plan-land-prep.sh.
#                          REQUIRED — asserted against the recomputed actual.
#   --release <kind>       Override the release kind (default: read from the plan's
#                          `> **Release:**` header, same source as plan-land-prep).
#   --pr <number|url>      PR to verify (default: the PR for the current branch).
#   --current <X.Y.Z>      Override the detected max tag (deterministic for tests).
#                          Forwarded to next-version.sh.
#   --no-cutover           Skip store assert/migrate entirely (tests).
#   --no-index-fill        Skip post-merge INDEX fill (tests / emergency).
#
# Output (machine-readable, on stdout):
#   PLAN_LABEL=<label>
#   MERGE_COMMIT=<sha>
#   PROSPECTIVE_VERSION=<X.Y.Z>
#   ACTUAL_VERSION=<X.Y.Z>
#   DRIFT=true|false
#   TAGGED=<X.Y.Z>                 (on success — the tag pushed)
#   CORRECTION_BRANCH=<name>       (only on DRIFT — the prepared correction branch)
#   CUTOVER_SKIPPED=assert-clean   (assert-first happy path; full migrate not run)
#   CUTOVER_TIMEOUT_CLASS=…        (when emergency full migrate runs)
#   INDEX_FILL=…                  (from plan-index-fill-on-land.sh when run)
#   PLAN_BUG_CLOSED=<id>          (finish-land succeeded; bug 60ad96f)
#   PLAN_BUG_CLOSE_SKIPPED=…      (no git-bug / no plan-bug; hermetic or pre-import)
#   PLAN_BUG_CLOSE_FAILED=<id>    (finish-land failed; tag still live)
#   STATUS=tagged|drift-correction
#
# Exit codes:
#   0  — merged, verified, tag ref pushed (+ assert-first / emergency migrate unless
#        --no-cutover). On drift, the actual version was still tagged and a correction
#        branch prepared; the script reports STATUS=drift-correction and exits 0 so
#        the caller opens the correction PR (never a `master` push).
#   1  — bad arguments, missing plan file, unresolvable release kind, PR not merged,
#        or a failed tag push.

REPO="$(git rev-parse --show-toplevel)"
SCRIPTS="$REPO/.claude/scripts"
GHPRM="$REPO/.claude/skills/gh-pr-merge/scripts"
NEXT_VERSION="$GHPRM/next-version.sh"
TAG_RELEASE="$GHPRM/tag-release.sh"
FINAL_TAG="$GHPRM/plan-final-tag.sh"
CUTOVER="$SCRIPTS/plan-cutover.sh"
INDEX_FILL="$SCRIPTS/plan-index-fill-on-land.sh"
PLANBUG="$SCRIPTS/plan-bug.sh"
RESOLVE="$SCRIPTS/plan-resolve.sh"
IMPORT="$SCRIPTS/plan-import.sh"
ASSERT_GITBUG="$SCRIPTS/plan-assert-gitbug.sh"

# Wall-clock bound (seconds) for best-effort emergency full migrate (D6).
# Happy path: plan-assert-gitbug clean → skip full migrate (hard-gate plan D4).
# Historical bug: default 120 equaled per-plan CUTOVER_PLAN_TIMEOUT and killed
# healthy SKIP-only walks mid-store (session 0.3.24), then mislabeled exit 124 as
# "deadlock". Policy (plan 2026-08-02 land-path tooling D2):
#   - Prefer NO outer kill when LAND_CUTOVER_TIMEOUT=0 (rely on per-plan wedge).
#   - Default outer is a high floor so a full SKIP-heavy walk can finish.
#   - Exit 124 is classed budget vs wedge via migrate resume-log (WEDGED line).
# Overridable by env (tests may set a small value).
: "${LAND_CUTOVER_TIMEOUT:=1800}"

# land_timeout_bin — the coreutils timeout binary (brew `timeout`, or g-prefixed
# `gtimeout`); empty if neither is present.
land_timeout_bin() {
    if command -v timeout >/dev/null 2>&1; then
        printf 'timeout'
    elif command -v gtimeout >/dev/null 2>&1; then
        printf 'gtimeout'
    fi
}

usage() {
    echo "Usage: plan-tag-on-merge.sh --plan <label> --prospective <X.Y.Z> [--release <kind>] [--pr <n|url>] [--current X.Y.Z] [--no-cutover] [--no-index-fill]" >&2
    exit 1
}

PLAN=""
PROSPECTIVE=""
RELEASE_OVERRIDE=""
PR_REF=""
CURRENT=""
DO_CUTOVER=true
DO_INDEX_FILL=true

while [[ $# -gt 0 ]]; do
    case "$1" in
        --plan)
            PLAN="${2:-}"
            shift 2
            ;;
        --prospective)
            PROSPECTIVE="${2:-}"
            shift 2
            ;;
        --release)
            RELEASE_OVERRIDE="${2:-}"
            shift 2
            ;;
        --pr)
            PR_REF="${2:-}"
            shift 2
            ;;
        --current)
            CURRENT="${2:-}"
            shift 2
            ;;
        --no-cutover)
            DO_CUTOVER=false
            shift
            ;;
        --no-index-fill)
            DO_INDEX_FILL=false
            shift
            ;;
        *)
            echo "Error: unknown argument '$1'" >&2
            usage
            ;;
    esac
done

[[ -n "$PLAN" ]] || {
    echo "Error: --plan <label> is required" >&2
    usage
}
[[ "$PROSPECTIVE" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || {
    echo "Error: --prospective <X.Y.Z> is required and must be a semver" >&2
    usage
}

# Resolve the plan file via the shared dual-form resolver (no title parse, I5).
resolve="$(/opt/homebrew/bin/bash "$SCRIPTS/plan-resolve.sh" "$PLAN")" || {
    echo "Error: could not resolve plan label '$PLAN'" >&2
    exit 1
}
plan_file_name="$(sed -n 's/^PLAN_FILE=//p' <<<"$resolve")"
PLAN_FILE="$REPO/plans/$plan_file_name"
[[ -f "$PLAN_FILE" ]] || {
    echo "Error: plan file not found: $PLAN_FILE" >&2
    exit 1
}

# Release kind: explicit override, else the plan's `> **Release:**` header (the
# same authoritative source plan-land-prep.sh read to produce the prospective).
if [[ -n "$RELEASE_OVERRIDE" ]]; then
    RELEASE="$RELEASE_OVERRIDE"
else
    RELEASE="$(
        grep -oiE '^>[[:space:]]*\*\*Release:\*\*[[:space:]]*(major|minor|patch)' "$PLAN_FILE" |
            grep -oiE '(major|minor|patch)$' |
            head -1 |
            tr '[:upper:]' '[:lower:]' || true
    )"
fi
case "$RELEASE" in
    major | minor | patch) ;;
    *)
        echo "Error: no '> **Release:** major|minor|patch' header in $PLAN_FILE" >&2
        exit 1
        ;;
esac

# --- Step 1: verify the PR is merged (design spec §6; verify-when-told) ---------
gh_json_args=(pr view)
[[ -n "$PR_REF" ]] && gh_json_args+=("$PR_REF")
gh_json_args+=(--json)
gh_json_args+=("state,mergeCommit")
pr_json="$(gh "${gh_json_args[@]}" 2>/dev/null)" || {
    echo "Error: could not read PR state via gh (is the PR open/merged and gh authenticated?)" >&2
    exit 1
}
pr_state="$(printf '%s' "$pr_json" | jq -r '.state // ""')"
MERGE_COMMIT="$(printf '%s' "$pr_json" | jq -r '.mergeCommit.oid // ""')"
if [[ "$pr_state" != "MERGED" ]]; then
    echo "Error: PR is not merged (state=$pr_state). Claude never merges; wait for the maintainer's merge, then re-run when told." >&2
    exit 1
fi
[[ -n "$MERGE_COMMIT" ]] || {
    echo "Error: PR reports MERGED but no mergeCommit oid — cannot tag the merge commit" >&2
    exit 1
}

# --- Step 2: fetch + recompute the ACTUAL version -------------------------------
git -C "$REPO" fetch --tags --quiet 2>/dev/null || true
# The `gh` API can report `mergeCommit` before this repo's default-refspec fetch has
# the object locally (a race right after the merge). Guarantee the merge commit is
# present before tag_actual tags it — fetch the specific SHA if missing, then HALT
# loudly if it is still absent. tag_actual tags by --commit SHA (never HEAD); this
# gate still matters so we never attempt a tag write against a missing object.
if ! git -C "$REPO" cat-file -e "${MERGE_COMMIT}^{commit}" 2>/dev/null; then
    git -C "$REPO" fetch --quiet origin "$MERGE_COMMIT" 2>/dev/null ||
        git -C "$REPO" fetch --quiet origin 2>/dev/null || true
fi
git -C "$REPO" cat-file -e "${MERGE_COMMIT}^{commit}" 2>/dev/null || {
    echo "Error: merge commit ${MERGE_COMMIT} is not available locally after fetch — refusing to tag (would otherwise land the tag on the wrong commit)." >&2
    exit 1
}
nv_args=(--bump "$RELEASE")
[[ -n "$CURRENT" ]] && nv_args+=(--current "$CURRENT")
ACTUAL="$(/opt/homebrew/bin/bash "$NEXT_VERSION" "${nv_args[@]}" | sed -n 's/^VERSION_TAG=//p')"
[[ "$ACTUAL" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || {
    echo "Error: next-version.sh did not emit a valid VERSION_TAG (got '$ACTUAL')" >&2
    exit 1
}

echo "PLAN_LABEL=${PLAN}"
echo "MERGE_COMMIT=${MERGE_COMMIT}"
echo "PROSPECTIVE_VERSION=${PROSPECTIVE}"
echo "ACTUAL_VERSION=${ACTUAL}"

# Short plan summary for the tag message (first non-empty prose line after the H1).
summary="$(
    awk 'NR>1 && $0 !~ /^[[:space:]]*$/ && $0 !~ /^[#>|-]/ { print; exit }' "$PLAN_FILE" |
        cut -c1-72
)"
[[ -n "$summary" ]] || summary="Plan ${PLAN} complete"
tag_msg="Plan ${PLAN} complete — ${summary}"

# assert_tag_targets_merge — post-tag assertion (Plan 2026-07-30-land-path-
# hardening Phase 4 / D4 / 14a41a0). After the tag write, the annotated tag must
# point at MERGE_COMMIT and that commit must be an ancestor of origin/master
# (the squash merge is on master's history). On failure: delete the local tag
# and best-effort delete the remote tag ref so a wrong tag is not left as the
# release marker, then return non-zero so the caller HALTs.
assert_tag_targets_merge() {
    local version="$1"
    local tagged expected master_ref
    tagged="$(git -C "$REPO" rev-list -n1 "$version" 2>/dev/null || true)"
    expected="$(git -C "$REPO" rev-parse "${MERGE_COMMIT}^{commit}")"
    if [[ -z "$tagged" ]]; then
        echo "Error: post-tag assertion: tag '${version}' not found after tag write." >&2
        return 1
    fi
    if [[ "$tagged" != "$expected" ]]; then
        echo "Error: post-tag assertion FAILED: tag '${version}' points at ${tagged}, expected merge commit ${expected}. Refusing to leave a tag on the wrong commit (14a41a0)." >&2
        git -C "$REPO" tag -d "$version" >/dev/null 2>&1 || true
        git -C "$REPO" push origin ":refs/tags/${version}" >/dev/null 2>&1 || true
        return 1
    fi
    if git -C "$REPO" rev-parse --verify --quiet origin/master >/dev/null 2>&1; then
        master_ref=origin/master
    elif git -C "$REPO" rev-parse --verify --quiet master >/dev/null 2>&1; then
        master_ref=master
    else
        echo "Error: post-tag assertion: neither origin/master nor master is available to check ancestry." >&2
        git -C "$REPO" tag -d "$version" >/dev/null 2>&1 || true
        git -C "$REPO" push origin ":refs/tags/${version}" >/dev/null 2>&1 || true
        return 1
    fi
    if ! git -C "$REPO" merge-base --is-ancestor "$tagged" "$master_ref"; then
        echo "Error: post-tag assertion FAILED: tag '${version}' commit ${tagged} is not an ancestor of ${master_ref} (orphaned/non-master tip; 14a41a0). Expected merge commit ${expected}." >&2
        git -C "$REPO" tag -d "$version" >/dev/null 2>&1 || true
        git -C "$REPO" push origin ":refs/tags/${version}" >/dev/null 2>&1 || true
        return 1
    fi
    return 0
}

# tag_actual — push ONLY the annotated tag ref onto the squash-merge commit.
#
# CRITICAL (14a41a0 class): NEVER tag HEAD and NEVER checkout the merge commit.
# After a GitHub squash-merge the worktree is almost always still on the PR branch
# tip (the pre-squash commit). Detaching to MERGE_COMMIT also fights the
# worktree-branch post-checkout lock. tag-release.sh --commit <sha> tags the
# object directly; HEAD and the current branch are left untouched.
#
# tag-release.sh recomputes the version from origin's max tag + bump (equals
# $ACTUAL after the fetch above), keeps collision retry + `plan:` trailer, and
# prints TAGGED=<X.Y.Z>. assert_tag_targets_merge then verifies identity + ancestry.
tag_actual() {
    local rc tagged_line version merge_sha
    # Resolve once; refuse if the merge object is missing (would otherwise let
    # tag-release fall through to HEAD — the pre-squash tip).
    if ! merge_sha="$(git -C "$REPO" rev-parse --verify "${MERGE_COMMIT}^{commit}" 2>/dev/null)"; then
        echo "Error: merge commit ${MERGE_COMMIT} is not a commit object; refusing to tag HEAD (would land the tag on the pre-squash branch tip)." >&2
        return 1
    fi
    # Belt-and-suspenders: if HEAD already equals the merge commit, still pass
    # --commit so a future refactor that drops --commit cannot reintroduce the
    # fail-open path.
    if tagged_line="$(
        /opt/homebrew/bin/bash "$TAG_RELEASE" --bump "$RELEASE" --plan-label "$PLAN" \
            --message "$tag_msg" --commit "$merge_sha"
    )"; then
        version="$(sed -n 's/^TAGGED=//p' <<<"$tagged_line")"
        if [[ -z "$version" ]] || ! assert_tag_targets_merge "$version"; then
            rc=1
        else
            rc=0
            printf '%s\n' "$tagged_line"
        fi
    else
        rc=1
    fi
    return $rc
}

# finish_plan_bug_at_land <version> — stamp landed: + close the plan-bug after the
# annotated tag is already pushed (bug 60ad96f). Best-effort / NON-BLOCKING like
# cutover: the release has landed; a git-bug wedge must not fail STATUS=tagged.
# Hermetic tests without git-bug skip cleanly (PLAN_BUG_CLOSE_SKIPPED=no-gitbug).
finish_plan_bug_at_land() {
    local ver="$1" resolve_out src bug_id finish_out finish_rc=0 ltb
    if ! command -v git-bug >/dev/null 2>&1 && ! git bug version >/dev/null 2>&1; then
        echo "PLAN_BUG_CLOSE_SKIPPED=no-gitbug"
        return 0
    fi
    if [[ ! -x "$PLANBUG" && ! -f "$PLANBUG" ]]; then
        echo "Warning: plan-bug.sh missing; plan-bug not closed after tag." >&2
        echo "PLAN_BUG_CLOSE_SKIPPED=no-plan-bug-sh"
        return 0
    fi
    resolve_out="$(/opt/homebrew/bin/bash "$RESOLVE" "$PLAN" 2>/dev/null || true)"
    src="$(printf '%s\n' "$resolve_out" | sed -n 's/^SOURCE=//p')"
    bug_id="$(printf '%s\n' "$resolve_out" | sed -n 's/^PLAN_BUG_ID=//p')"
    # Early-import may not exist yet if cutover timed out — import this one plan.
    if [[ "$src" != "gitbug" || -z "$bug_id" ]]; then
        local plan_file="$REPO/plans/${PLAN}.md"
        if [[ -f "$plan_file" && -f "$IMPORT" ]]; then
            ltb="$(land_timeout_bin)"
            if [[ -n "$ltb" ]]; then
                "$ltb" "${LAND_CUTOVER_TIMEOUT}" /opt/homebrew/bin/bash "$IMPORT" import --file "$plan_file" >/dev/null 2>&1 || true
            else
                /opt/homebrew/bin/bash "$IMPORT" import --file "$plan_file" >/dev/null 2>&1 || true
            fi
            resolve_out="$(/opt/homebrew/bin/bash "$RESOLVE" "$PLAN" 2>/dev/null || true)"
            src="$(printf '%s\n' "$resolve_out" | sed -n 's/^SOURCE=//p')"
            bug_id="$(printf '%s\n' "$resolve_out" | sed -n 's/^PLAN_BUG_ID=//p')"
        fi
    fi
    if [[ "$src" != "gitbug" || -z "$bug_id" ]]; then
        echo "Warning: plan-bug for '${PLAN}' not in store after land; cannot stamp landed:/close (SOURCE=${src:-?}). Run plan-import + plan-bug finish-land by hand." >&2
        echo "PLAN_BUG_CLOSE_SKIPPED=no-plan-bug"
        return 0
    fi
    finish_out="$(/opt/homebrew/bin/bash "$PLANBUG" finish-land --plan "$bug_id" --version "$ver" 2>&1)" || finish_rc=$?
    if [[ "$finish_rc" -ne 0 ]]; then
        echo "Warning: plan-bug finish-land failed for ${PLAN} (${bug_id:0:7}) version ${ver} (rc=${finish_rc}); tag is live. Recovery: bash .claude/scripts/plan-bug.sh finish-land --plan ${bug_id} --version ${ver}" >&2
        printf '%s\n' "$finish_out" | sed 's/^/  /' >&2 || true
        echo "PLAN_BUG_CLOSE_FAILED=${bug_id}"
        return 0
    fi
    # Forward machine-readable lines from finish-land.
    while IFS= read -r line; do
        case "$line" in
            PLAN_BUG_CLOSED=* | LANDED=*) printf '%s\n' "$line" ;;
        esac
    done <<<"$finish_out"
    return 0
}

# run_index_fill <version> — post-merge INDEX fill + correction PR (D6/D7).
# Best-effort: never fails the land path (tag is already pushed). --no-index-fill
# skips entirely. Network is live by default; tests use --no-index-fill or the
# fill script's own hermetic suite with --no-network.
run_index_fill() {
    local ver="$1"
    $DO_INDEX_FILL || return 0
    if [[ ! -x "$INDEX_FILL" && ! -f "$INDEX_FILL" ]]; then
        echo "Warning: plan-index-fill-on-land.sh missing; INDEX not filled." >&2
        return 0
    fi
    # Cutover timeout/deadlock must not skip fill: run fill outside cutover.
    local fill_out fill_rc=0
    fill_out="$(/opt/homebrew/bin/bash "$INDEX_FILL" --plan "$PLAN" --version "$ver" 2>&1)" || fill_rc=$?
    # Forward fill's machine-readable lines (INDEX_FILL=, STATUS= from fill is
    # renamed via prefixing to avoid clobbering land STATUS=).
    while IFS= read -r line; do
        case "$line" in
            PLAN_LABEL=* | VERSION=*) ;;
            STATUS=*)
                # Fill STATUS is advisory; land STATUS is set by the caller.
                echo "INDEX_FILL_STATUS=${line#STATUS=}"
                ;;
            *)
                printf '%s\n' "$line"
                ;;
        esac
    done <<<"$fill_out"
    if [[ "$fill_rc" -ne 0 ]]; then
        echo "Warning: plan-index-fill-on-land.sh exited ${fill_rc}; tag is already live. Recovery: bash .claude/scripts/plan-index-fill-on-land.sh --plan ${PLAN} --version ${ver}" >&2
    fi
    return 0
}

if [[ "$ACTUAL" == "$PROSPECTIVE" ]]; then
    # --- Step 3: no drift — tag the merge commit, then ignite the store ----------
    echo "DRIFT=false"
    tag_actual || {
        echo "Error: tag-release.sh failed to push the tag ref for $ACTUAL" >&2
        exit 1
    }
    if $DO_CUTOVER; then
        # D4 (hard-gate plan): assert-first happy path. Tag ref is ALREADY pushed —
        # store work is best-effort and must not fail STATUS=tagged.
        # 1) Single-plan import --file when the plan is not yet SOURCE=gitbug.
        # 2) plan-assert-gitbug; if clean, SKIP full migrate.
        # 3) Full plan-cutover migrate is emergency repair only (empty/corrupt store
        #    when the landing plan still does not assert SOURCE=gitbug).
        plan_file="$REPO/plans/${PLAN}.md"
        if [[ -f "$plan_file" && -f "$IMPORT" ]]; then
            /opt/homebrew/bin/bash "$IMPORT" import --file "$plan_file" >/dev/null 2>&1 || true
        fi
        assert_rc=0
        if [[ -x "$ASSERT_GITBUG" || -f "$ASSERT_GITBUG" ]]; then
            /opt/homebrew/bin/bash "$ASSERT_GITBUG" "$PLAN" >/dev/null 2>&1 || assert_rc=$?
        else
            assert_rc=2
        fi
        if [[ "$assert_rc" -eq 0 ]]; then
            echo "CUTOVER_SKIPPED=assert-clean"
            echo "Land: plan-assert-gitbug clean for '${PLAN}' — skip full plan-cutover migrate (emergency repair only when assert fails)." >&2
        else
            echo "Land: plan-assert-gitbug exit ${assert_rc} for '${PLAN}' — emergency full migrate (not required when a single plan already asserts clean)." >&2
            cutover_rc=0
            ltb="$(land_timeout_bin)"
            resume_log="$(mktemp "${TMPDIR:-/tmp}/land-cutover-resume.XXXXXX")"
            cutover_cmd=(/opt/homebrew/bin/bash "$CUTOVER" migrate --resume-log "$resume_log")
            outer="$LAND_CUTOVER_TIMEOUT"
            if [[ -n "$ltb" && "$outer" -gt 0 ]]; then
                "$ltb" "$outer" "${cutover_cmd[@]}" || cutover_rc=$?
            else
                "${cutover_cmd[@]}" || cutover_rc=$?
            fi
            if [[ "$cutover_rc" -eq 124 ]]; then
                if grep -q ' WEDGED ' "$resume_log" 2>/dev/null; then
                    wedge_slug="$(awk '/ WEDGED /{print $NF; exit}' "$resume_log" 2>/dev/null || true)"
                    echo "CUTOVER_TIMEOUT_CLASS=wedge" >&2
                    echo "Warning: emergency land-time migrate TIMED OUT after ${outer}s on named wedge '${wedge_slug:-?}' (per-plan hang / aa5d54f class). Tag is live. Re-run: plan-cutover.sh migrate --resume-log <path> (SOURCE=file fallback stays live)." >&2
                else
                    echo "CUTOVER_TIMEOUT_CLASS=budget" >&2
                    last="$(tail -n1 "$resume_log" 2>/dev/null || true)"
                    echo "Warning: emergency land-time migrate TIMED OUT after ${outer}s (outer budget exhausted — not proven bleve deadlock). Last progress: ${last:-none}. Tag is live. Re-run: plan-cutover.sh migrate (resumable SKIPs). SOURCE=file fallback stays live." >&2
                fi
            elif [[ "$cutover_rc" -ne 0 ]]; then
                echo "CUTOVER_TIMEOUT_CLASS=error" >&2
                echo "Warning: emergency land-time migrate exited ${cutover_rc} (round-trip drift or import error); the tag ref is pushed but the store is not to be trusted (SOURCE=file fallback stays live)." >&2
            else
                echo "CUTOVER_TIMEOUT_CLASS=ok"
            fi
            rm -f "$resume_log"
        fi
    fi
    # Store-side land half (60ad96f): stamp landed: + close after tag (best-effort).
    finish_plan_bug_at_land "$ACTUAL"
    # INDEX fill runs even if cutover timed out / failed (must not skip fill).
    run_index_fill "$ACTUAL"
    echo "STATUS=tagged"
    exit 0
fi

# --- Step 4: DRIFT (D6 post-merge reconcile) — never a `master` push ------------
# A parallel plan-final landed between prep and tag, so the baked prospective is
# stale. Do NOT push `master`. Re-stamp Landed:/INDEX for the ACTUAL version on a
# fresh correction branch and STOP for a correction PR — while still tagging the
# ACTUAL version so the release is not lost.
echo "DRIFT=true"
echo "Warning: prospective ($PROSPECTIVE) != actual ($ACTUAL) — a parallel plan-final landed in between (D6 post-merge drift). Preparing a correction PR; no master push." >&2

correction_branch="correction/${PLAN}-${ACTUAL}"
git -C "$REPO" -c advice.detachedHead=false checkout --quiet -B "$correction_branch" "$MERGE_COMMIT"
# Re-stamp the plan's Landed: header to the ACTUAL version (idempotent writer).
/opt/homebrew/bin/bash "$FINAL_TAG" --stamp-landed --plan "$PLAN" --version "$ACTUAL" >/dev/null
git -C "$REPO" add -- "$PLAN_FILE" >/dev/null 2>&1 || true
if ! git -C "$REPO" diff --cached --quiet; then
    git -C "$REPO" commit -q -m "Correct Landed: for Plan ${PLAN} to ${ACTUAL} (post-merge version drift, D6)"
fi

# Tag the ACTUAL version on the merge commit regardless (the release must land).
tag_actual || {
    echo "Error: tag-release.sh failed to push the tag ref for $ACTUAL (drift path)" >&2
    exit 1
}
# Store-side land half on drift path too (60ad96f).
finish_plan_bug_at_land "$ACTUAL"
# INDEX fill for ACTUAL (separate index-fill/* PR; does not push master).
run_index_fill "$ACTUAL"
echo "CORRECTION_BRANCH=${correction_branch}"
echo "STATUS=drift-correction"
echo "Prepared correction branch '$correction_branch' with the corrected Landed: header. Push it and open a correction PR — never push master. INDEX fill is a separate index-fill/* branch when needed." >&2
exit 0
