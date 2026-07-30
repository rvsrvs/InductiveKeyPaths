#!/opt/homebrew/bin/bash
set -euo pipefail
# plan-land-prep.sh — scripted, on-branch PR preparation for a plan-final land.
#
# Part of Plan 2026-07-29-scripted-master-safe-pr-landing-and-bot-commit-identity,
# Phase 3. The keystone of the master-safe land: it computes the concrete
# ("prospective") version ON THE BRANCH — max origin tag + the plan's declared
# release bump, which is knowable before the merge because origin's tags do not
# change while a PR is open — and bakes every land-time file edit into the branch
# so the maintainer's squash carries them into `master` atomically. This deletes
# the entire class of post-merge direct-to-`master` edits (bug f8d04b6).
#
# Deterministic, idempotent, re-runnable (D6: a pre-merge drift reconcile is just a
# re-run). Never regenerates plans/INDEX.md from a partial git-bug store (D4/I4):
# the INDEX row is edited additively, in place, keyed on the plan's own link.
#
# Steps performed (design spec §C; plan Phase 3 Steps 1–6):
#   1. Resolve the plan label + final phase EXPLICITLY (arguments — no PR-title
#      parse; kills the 9bdba6a class, I5).
#   2. Compute the prospective version via next-version.sh --bump <release-kind>,
#      reading the kind from the plan's `> **Release:**` header.
#   3. Stamp `> **Landed:** X.Y.Z` via plan-final-tag.sh --stamp-landed (idempotent).
#   4. Fill the plan's plans/INDEX.md row ADDITIVELY with the prospective tag URL —
#      a single-row in-place edit, never a whole-file regen (D4).
#   5. Append implementation history via the hardened plan-log.sh anchor.
#   6. Squash the branch into ONE reviewable commit and emit the diff summary +
#      the prospective version for the PR body.
#
# Usage:
#   plan-land-prep.sh --plan <label> --final-phase <N> [options]
#
#   --plan <label>         Plan label (date-slug or Dewey id). REQUIRED.
#   --final-phase <N>      The plan's final phase number. REQUIRED (resolved
#                          explicitly from plan state by the caller; passed here so
#                          nothing downstream parses free text).
#   --current <X.Y.Z>      Override the detected max tag (deterministic for tests /
#                          reconcile). Forwarded to next-version.sh.
#   --base <commit-ish>    Squash/history base (default: origin/master).
#   --no-squash            Do every edit + commit but skip the branch squash (used
#                          by the additive-INDEX and idempotency bats cases, which
#                          assert the file surgery without a rebase).
#   --repo-url <url>       Releases URL base for the INDEX tag cell (default:
#                          https://github.com/rvsrvs/InductiveKeyPaths/releases/tag).
#
# Output (machine-readable, on stdout):
#   PLAN_LABEL=<label>
#   FINAL_PHASE=<N>
#   RELEASE=<kind>
#   PROSPECTIVE_VERSION=<X.Y.Z>
#   INDEX_ROW_FILLED=<label>
#   LANDED_STAMPED=<X.Y.Z>
#   SQUASHED=true|false
#
# Exit codes:
#   0  — prep complete (all edits applied; branch squashed unless --no-squash)
#   1  — bad arguments, missing plan file, unresolvable release kind/version, or a
#        missing INDEX row for the plan

REPO="$(git rev-parse --show-toplevel)"
SCRIPTS="$REPO/.claude/scripts"
NEXT_VERSION="$REPO/.claude/skills/gh-pr-merge/scripts/next-version.sh"
FINAL_TAG="$REPO/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh"
PLAN_LOG="$REPO/.claude/skills/plan-archive/scripts/plan-log.sh"

usage() {
    echo "Usage: plan-land-prep.sh --plan <label> --final-phase <N> [--current X.Y.Z] [--base <ref>] [--no-squash] [--repo-url <url>]" >&2
    exit 1
}

PLAN=""
FINAL_PHASE=""
CURRENT=""
BASE="origin/master"
DO_SQUASH=true
REPO_URL="https://github.com/rvsrvs/InductiveKeyPaths/releases/tag"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --plan)
            PLAN="${2:-}"
            shift 2
            ;;
        --final-phase)
            FINAL_PHASE="${2:-}"
            shift 2
            ;;
        --current)
            CURRENT="${2:-}"
            shift 2
            ;;
        --base)
            BASE="${2:-}"
            shift 2
            ;;
        --no-squash)
            DO_SQUASH=false
            shift
            ;;
        --repo-url)
            REPO_URL="${2:-}"
            shift 2
            ;;
        *)
            echo "Error: unknown argument '$1'" >&2
            usage
            ;;
    esac
done

# --- Step 1: resolve plan + final phase explicitly (no title parse, I5) ---------
[[ -n "$PLAN" ]] || {
    echo "Error: --plan <label> is required" >&2
    usage
}
[[ -n "$FINAL_PHASE" ]] || {
    echo "Error: --final-phase <N> is required" >&2
    usage
}

# Resolve the plan file via the shared dual-form resolver.
resolve="$(bash "$SCRIPTS/plan-resolve.sh" "$PLAN")" || {
    echo "Error: could not resolve plan label '$PLAN'" >&2
    exit 1
}
plan_file_name="$(sed -n 's/^PLAN_FILE=//p' <<<"$resolve")"
PLAN_FILE="$REPO/plans/$plan_file_name"
[[ -f "$PLAN_FILE" ]] || {
    echo "Error: plan file not found: $PLAN_FILE" >&2
    exit 1
}

# A date-slug label links to <slug>.md; a Dewey label to Plan<id>.md — the same
# convention plan-index.sh uses, so the INDEX row key matches exactly.
if [[ "$PLAN" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9-]+$ ]]; then
    INDEX_LINK="[${PLAN}](${PLAN}.md)"
else
    INDEX_LINK="[${PLAN}](Plan${PLAN}.md)"
fi

# --- Step 2: prospective version = max origin tag + declared release bump -------
# Read the release kind from the plan's `> **Release:** <kind>` header. (The plan
# is not yet imported to git-bug — SOURCE=file — so the header is authoritative;
# a fully-ignited store would carry a release: label, but this plan never depends
# on ignition, D4.)
RELEASE="$(
    grep -oiE '^>[[:space:]]*\*\*Release:\*\*[[:space:]]*(major|minor|patch)' "$PLAN_FILE" |
        grep -oiE '(major|minor|patch)$' |
        head -1 |
        tr '[:upper:]' '[:lower:]' || true
)"
case "$RELEASE" in
    major | minor | patch) ;;
    *)
        echo "Error: no '> **Release:** major|minor|patch' header in $PLAN_FILE" >&2
        exit 1
        ;;
esac

nv_args=(--bump "$RELEASE")
[[ -n "$CURRENT" ]] && nv_args+=(--current "$CURRENT")
PROSPECTIVE="$(bash "$NEXT_VERSION" "${nv_args[@]}" | sed -n 's/^VERSION_TAG=//p')"
[[ "$PROSPECTIVE" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || {
    echo "Error: next-version.sh did not emit a valid VERSION_TAG (got '$PROSPECTIVE')" >&2
    exit 1
}

# --- Step 3: stamp `> **Landed:** X.Y.Z` (idempotent) ---------------------------
bash "$FINAL_TAG" --stamp-landed --plan "$PLAN" --version "$PROSPECTIVE" >/dev/null

# --- Step 4: fill the INDEX row ADDITIVELY (single row, in place; never regen) --
# Delegate to plan-index.sh's `set-row` — the first-class additive single-row edit
# (Plan 2026-07-29-verified-git-bug-store-migration-and-mechanical-land, Phase 2,
# D4). It rewrites exactly one row's $4 Version, $5 Status, $6 Tag keyed on the
# plan link and leaves every other row byte-for-byte untouched, AND is reachable
# under partial gitbug ignition (it is deliberately absent from plan-index.sh's
# whole-file regen short-circuit), so a 2-of-N store never triggers the
# plan-project.sh regen that dropped 28 file-only rows during 0.3.10 (bug 8b0f94a).
# The row it writes is byte-identical to the row plan-project.sh index projects for
# this plan once fully ignited, so additive and projected states converge. This
# replaces the inline awk the land path previously re-implemented (Phase 2 Step 3).
PLAN_INDEX_CLI="$REPO/.claude/skills/plan-archive/scripts/plan-index.sh"
INDEX="$REPO/plans/INDEX.md"
[[ -f "$INDEX" ]] || {
    echo "Error: plans/INDEX.md not found" >&2
    exit 1
}
grep -qF "$INDEX_LINK" "$INDEX" || {
    echo "Error: no INDEX row for plan link '$INDEX_LINK' — expected an existing planned/in-progress row to fill" >&2
    exit 1
}
tag_url="${REPO_URL}/${PROSPECTIVE}"
bash "$PLAN_INDEX_CLI" set-row "$PLAN" "$tag_url" >/dev/null || {
    echo "Error: additive INDEX edit failed to match the plan row" >&2
    exit 1
}

# --- Step 5: append implementation history via the hardened plan-log.sh anchor --
bash "$PLAN_LOG" "$PLAN" --base "$BASE" >/dev/null || {
    echo "Error: plan-log.sh failed" >&2
    exit 1
}

# --- Emit the machine-readable summary ------------------------------------------
echo "PLAN_LABEL=${PLAN}"
echo "FINAL_PHASE=${FINAL_PHASE}"
echo "RELEASE=${RELEASE}"
echo "PROSPECTIVE_VERSION=${PROSPECTIVE}"
echo "INDEX_ROW_FILLED=${PLAN}"
echo "LANDED_STAMPED=${PROSPECTIVE}"

# --- Step 6: squash the branch into one reviewable commit -----------------------
# Squash every commit since $BASE (the phase commits + these land-prep edits) into
# a single reviewable commit whose subject is the canonical plan-final form. The
# working-tree edits above are committed first, then the whole range is soft-reset
# to $BASE and re-committed once. Idempotent: a re-run after a prior squash sees a
# single commit range and re-collapses it to one commit (D6 reconcile).
if ! $DO_SQUASH; then
    echo "SQUASHED=false"
    exit 0
fi

# Stage the land-prep edits (plan file + INDEX). Committing them here keeps the
# soft-reset range complete; the immediate reset folds them into the squash.
git -C "$REPO" add -- "$PLAN_FILE" "$INDEX" >/dev/null 2>&1 || true
if ! git -C "$REPO" diff --cached --quiet; then
    git -C "$REPO" commit -q -m "land-prep: stamp Landed:${PROSPECTIVE} + fill INDEX + history"
fi

squash_subject="Plan ${PLAN} · Phase ${FINAL_PHASE} — land ${PROSPECTIVE}"
git -C "$REPO" reset -q --soft "$BASE"
git -C "$REPO" commit -q -m "$squash_subject"
echo "SQUASHED=true"
