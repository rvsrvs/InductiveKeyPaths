#!/usr/bin/env bash
# when: the maintainer has told you a plan-final PR is merged and the bot must run its post-merge
#   land step — assert actual==prospective version, push the annotated tag ref (with `plan:`
#   trailer) on the master merge commit, and ensure the landing plan is in the git-bug store. Never merges or pushes master.
# usage: plan-tag-on-merge.sh --plan <label> --prospective <X.Y.Z> [--release <kind>] [--pr <n|url>] [--current X.Y.Z] [--no-cutover] [--index-fill] [--no-index-fill]
#        plan-tag-on-merge.sh --no-plan --release <kind> --prospective <X.Y.Z> [--pr <n|url>] [--current X.Y.Z] [--no-cutover]
# approved: yes
# Re-exec under bash 5+ if PATH resolved an older bash (hooks/MCP can carry a stripped PATH).
if ((BASH_VERSINFO[0] < 5)); then
    # shellcheck disable=SC2016  # ${BASH_VERSINFO[0]} expands in the probed shell, not here.
    for _b in $(command -v -a bash 2>/dev/null) /opt/homebrew/bin/bash /usr/local/bin/bash; do
        [ -x "$_b" ] || continue
        _v=$("$_b" -c 'echo ${BASH_VERSINFO[0]}' 2>/dev/null) || continue
        [ "${_v:-0}" -ge 5 ] && exec "$_b" "$0" "$@"
    done
    echo "requires bash 5+ (found $BASH_VERSION; none on PATH or either Homebrew prefix)" >&2
    exit 78
fi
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
#      collision retry + `plan:` trailer) to the merge commit, then runs the
#      idempotent git-bug store cutover (plan-cutover.sh).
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
#   --plan <label>         Plan label (date-slug or Dewey id). REQUIRED unless
#                          --no-plan is given. Resolved EXPLICITLY (no PR-title
#                          parse; I5), same as plan-land-prep.sh.
#   --no-plan              Ad-hoc release: no plan file, no plan-bug binding.
#                          Mutually exclusive with --plan. Requires --release.
#                          Tag gets `plan: none` trailer.
#   --prospective <X.Y.Z>  The version baked into the squash by plan-land-prep.sh.
#                          REQUIRED — asserted against the recomputed actual.
#   --release <kind>       Override the release kind (default: read from the plan's
#                          `> **Release:**` header). REQUIRED when --no-plan.
#   --pr <number|url>      PR to verify (default: the PR for the current branch).
#   --current <X.Y.Z>      Override the detected max tag (deterministic for tests).
#                          Forwarded to next-version.sh.
#   --no-cutover           Skip the single-plan store import check (tests).
#   --index-fill           Run post-merge plans/INDEX.md fill + index-fill/* correction
#                          PR. Default is ON — ensures every landed plan has a catalog
#                          row so plans/INDEX.md stays in sync without manual recovery.
#   --no-index-fill        Opt-out: skip the INDEX fill (tests or no-network scenarios).
#
# Output (machine-readable, on stdout):
#   PLAN_LABEL=<label>
#   MERGE_COMMIT=<sha>
#   PROSPECTIVE_VERSION=<X.Y.Z>
#   ACTUAL_VERSION=<X.Y.Z>
#   DRIFT=true|false
#   TAGGED=<X.Y.Z>                 (on success — the tag pushed)
#   CORRECTION_BRANCH=<name>       (only on DRIFT — the prepared correction branch)
#   INDEX_FILL=skipped|…          (skipped when --no-index-fill; else fill script lines)
#   PLAN_BUG_CLOSED=<id>          (finish-land succeeded; bug 60ad96f)
#   PLAN_BUG_CLOSE_SKIPPED=…      (no git-bug / no plan-bug; hermetic or pre-import)
#   PLAN_BUG_CLOSE_FAILED=<id>    (finish-land failed; tag still live)
#   NO_PLAN=true                  (only when --no-plan; plan-bug binding skipped)
#   STATUS=tagged|drift-correction
#
# Exit codes:
#   0  — merged, verified, tag ref pushed (+ cutover unless --no-cutover). On drift,
#        the actual version was still tagged and a correction branch prepared; the
#        script reports STATUS=drift-correction and exits 0 so the caller opens the
#        correction PR (never a `master` push).
#   1  — bad arguments, missing plan file, unresolvable release kind, PR not merged,
#        or a failed tag push.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source-path=SCRIPTDIR source=lib/plan-tag-on-merge-lib.sh
source "$SCRIPT_DIR/lib/plan-tag-on-merge-lib.sh"
# shellcheck source-path=SCRIPTDIR source=lib/plan-tag-on-merge-wiki-lib.sh
source "$SCRIPT_DIR/lib/plan-tag-on-merge-wiki-lib.sh"
# shellcheck source-path=SCRIPTDIR source=lib/plan-tag-on-merge-land-lib.sh
source "$SCRIPT_DIR/lib/plan-tag-on-merge-land-lib.sh"
# shellcheck source-path=SCRIPTDIR source=lib/plan-tag-on-merge-args-lib.sh
source "$SCRIPT_DIR/lib/plan-tag-on-merge-args-lib.sh"

export REPO
REPO="$(git rev-parse --show-toplevel)"
export SCRIPTS="$SCRIPT_DIR"
# gh-pr-merge is the `vcs` pack — cross-pack, so these three resolve by name (B10).
export NEXT_VERSION TAG_RELEASE FINAL_TAG
NEXT_VERSION="$(harness exec --path next-version.sh)"
TAG_RELEASE="$(harness exec --path tag-release.sh)"
FINAL_TAG="$(harness exec --path plan-final-tag.sh)"
export INDEX_FILL="$SCRIPTS/plan-index-fill-on-land.sh"
export PLANBUG="$SCRIPTS/plan-bug.sh"
export RESOLVE="$SCRIPTS/plan-resolve.sh"
export IMPORT="$SCRIPTS/plan-import.sh"

# Wall-clock bound (seconds) for the best-effort land-time cutover (D6).
: "${LAND_CUTOVER_TIMEOUT:=120}"
export LAND_CUTOVER_TIMEOUT

export PLAN PROSPECTIVE RELEASE_OVERRIDE PR_REF CURRENT
export DO_CUTOVER DO_INDEX_FILL NO_PLAN PLAN_FILE RELEASE
export MERGE_COMMIT ACTUAL tag_msg

ptm_parse_args "$@" || exit 1
ptm_resolve_plan_and_release || exit 1
ptm_verify_pr || exit 1
ptm_compute_actual || exit 1

if [[ "$ACTUAL" == "$PROSPECTIVE" ]]; then
    ptm_land_matching || exit 1
    exit 0
fi
ptm_land_drift || exit 1
