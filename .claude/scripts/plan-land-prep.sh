#!/usr/bin/env bash
# when: you are landing a plan's final phase and must prepare the merge-ready PR on the branch —
#   compute the prospective version, stamp `Landed:`, append implementation history, and squash
#   the branch into one reviewable commit — before handing off to gh-pr-create.
# usage: plan-land-prep.sh --plan <label> --final-phase <N> [--current X.Y.Z] [--base <ref>] [--no-squash] [--repo-url <url>]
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
# re-run). Feature branches never stage plans/INDEX.md (Plan
# 2026-07-30-index-master-only-land-fill D1/D8): INDEX fill is deferred to the
# post-merge land path (plan-tag-on-merge → index-fill + correction PR).
#
# Steps performed (design spec §C; plan Phase 3 Steps 1–6, INDEX deferred Phase 3
# of index-master-only-land-fill):
#   1. Resolve the plan label + final phase EXPLICITLY (arguments — no PR-title
#      parse; kills the 9bdba6a class, I5).
#   2. Compute the prospective version via next-version.sh --bump <release-kind>,
#      reading the kind from the plan's `> **Release:**` header.
#   3. Stamp `> **Landed:** X.Y.Z` via plan-final-tag.sh --stamp-landed (idempotent).
#   4. (Deferred) INDEX row fill — not on the feature branch; post-merge only.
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
#                          by the idempotency / INDEX-untouched bats cases, which
#                          assert the file surgery without a rebase).
#   --repo-url <url>       Accepted for back-compat (INDEX fill no longer runs on
#                          the branch). Ignored. Default unused.
#
# Output (machine-readable, on stdout):
#   PLAN_LABEL=<label>
#   FINAL_PHASE=<N>
#   RELEASE=<kind>
#   PROSPECTIVE_VERSION=<X.Y.Z>
#   INDEX_DEFERRED=true
#   LANDED_STAMPED=<X.Y.Z>
#   SQUASHED=true|false
#
# Exit codes:
#   0  — prep complete (all edits applied; branch squashed unless --no-squash)
#   1  — bad arguments, missing plan file, or unresolvable release kind/version

REPO="$(git rev-parse --show-toplevel)"
SCRIPTS="$REPO/.claude/scripts"
# Land-time versioning lives with gh-pr-merge, which is the `vcs` pack — a cross-pack
# call, so it resolves by name rather than by path (B10; F10, Rec E).
NEXT_VERSION="$(harness exec --path next-version.sh)"
FINAL_TAG="$(harness exec --path plan-final-tag.sh)"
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
            # Back-compat: INDEX fill no longer runs on the branch (D1/D8).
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
PROSPECTIVE="$(/opt/homebrew/bin/bash "$NEXT_VERSION" "${nv_args[@]}" | sed -n 's/^VERSION_TAG=//p')"
[[ "$PROSPECTIVE" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || {
    echo "Error: next-version.sh did not emit a valid VERSION_TAG (got '$PROSPECTIVE')" >&2
    exit 1
}

# --- Step 3: stamp `> **Landed:** X.Y.Z` (idempotent) ---------------------------
/opt/homebrew/bin/bash "$FINAL_TAG" --stamp-landed --plan "$PLAN" --version "$PROSPECTIVE" >/dev/null

# --- Step 4: INDEX deferred (feature branch never stages INDEX) ---------------
# Plan 2026-07-30-index-master-only-land-fill D1/D8 / bugs 40837a2 + cf0d897:
# do not call plan-index set-row, do not require an INDEX row, and do not stage
# plans/INDEX.md. Post-merge index-fill (Phase 4 of that plan) owns INDEX.

# --- Step 5: append implementation history via the hardened plan-log.sh anchor --
/opt/homebrew/bin/bash "$PLAN_LOG" "$PLAN" --base "$BASE" >/dev/null || {
    echo "Error: plan-log.sh failed" >&2
    exit 1
}

# --- Step 5b: close any open plan-stop-triage bugs for this landing plan --------
# Now that this plan is landing, any auto-filed STOP bugs are stale. Best-effort:
# a close failure never aborts land-prep (the plan is landing regardless).
/opt/homebrew/bin/bash "$SCRIPTS/plan-close-stop-bugs.sh" --plan "$PLAN" || \
    echo "Warning: plan-close-stop-bugs.sh exited non-zero (STOP bugs may remain open)" >&2

# --- Emit the machine-readable summary ------------------------------------------
echo "PLAN_LABEL=${PLAN}"
echo "FINAL_PHASE=${FINAL_PHASE}"
echo "RELEASE=${RELEASE}"
echo "PROSPECTIVE_VERSION=${PROSPECTIVE}"
echo "INDEX_DEFERRED=true"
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

# Stage land-prep edits on the plan file only — never plans/INDEX.md (D1/D8).
git -C "$REPO" add -- "$PLAN_FILE" >/dev/null 2>&1 || true
if ! git -C "$REPO" diff --cached --quiet; then
    git -C "$REPO" commit -q -m "land-prep: stamp Landed:${PROSPECTIVE} + history (INDEX deferred)"
fi

squash_subject="Plan ${PLAN} · Phase ${FINAL_PHASE} — land ${PROSPECTIVE}"
git -C "$REPO" reset -q --soft "$BASE"
git -C "$REPO" commit -q -m "$squash_subject"
echo "SQUASHED=true"
