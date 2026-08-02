#!/opt/homebrew/bin/bash
set -euo pipefail
# pr-preflight.sh — the deterministic derivation behind gh-pr-create Steps 2–5.
#
# Extracted from gh-pr-create SKILL.md (bug 18eb94a): Steps 2–5 were a contiguous run of raw
# git+gh query mechanism (confirm-pushed / detect-base / check-existing-PR / summarise-commits)
# re-executed one command at a time. This script runs that derivation ONCE and emits a
# machine-readable verdict plus the commit material the agent drafts from. The judgment —
# drafting the PR title and body — stays in the skill; this script only reports the facts the
# skill's gates and drafting act on. It never pushes, rebases, or opens a PR.
#
# Behavior-preserving notes vs. the old prose:
#   * Step 3's "if the branch looks unrebased, stop" eyeball check becomes the deterministic
#     BEHIND_BASE count (commits in the base not yet in HEAD; >0 ⇒ a rebase is needed).
#   * Worktree branches (wt/*) pin BASE to master, exactly as the prose stated; otherwise BASE
#     is the gh default branch, falling back to main when gh is unavailable or errors.
#   * EXISTING_PR is true only for an OPEN PR (MERGED/CLOSED on the same branch do not block
#     a new PR — worktree branches reuse wt/* across lands).
#   * Plan-final land gate: if BASE..HEAD changes a plan whose final phase is complete but
#     Landed: is still a placeholder, LAND_PREP_REQUIRED=true (must run plan-land-prep.sh
#     before gh-pr-create). When HEAD is already a land-prep squash subject, PLAN_FINAL=true
#     and PLAN_LABEL / FINAL_PHASE / PROSPECTIVE_VERSION are emitted for the canonical title.
#
# Output (stdout). A KEY=value verdict block, a blank line, then delimited commit material:
#   BRANCH=<current branch>
#   REMOTE_EXISTS=true|false
#   UNPUSHED=<n>
#   BASE=<base branch>
#   BASE_REF=<origin/base|base>
#   BEHIND_BASE=<n>
#   EXISTING_PR=true|false           # OPEN only
#   EXISTING_PR_URL=… / EXISTING_PR_STATE=…   # when EXISTING_PR=true
#   COMMIT_COUNT=<n>
#   LAND_PREP_REQUIRED=true|false
#   LAND_PREP_PLAN=<slug>            # when REQUIRED
#   LAND_PREP_FINAL_PHASE=<token>    # when REQUIRED
#   PLAN_FINAL=true|false            # land-prep squash already on HEAD
#   PLAN_LABEL=… FINAL_PHASE=… PROSPECTIVE_VERSION=…   # when PLAN_FINAL=true
#
# Exit codes:
#   0  — derivation emitted (whatever the gate verdicts say)
#   1  — not in a git repository, or a required git command failed

usage() {
    echo "Usage: pr-preflight.sh            # derive gh-pr-create Steps 2–5 for the current branch" >&2
    exit 1
}

[[ $# -eq 0 ]] || usage

REPO="$(git rev-parse --show-toplevel 2>/dev/null)" || {
    echo "Error: not inside a git repository." >&2
    exit 1
}
cd "$REPO"

BRANCH="$(git rev-parse --abbrev-ref HEAD)"

# --- Step 2: is the branch pushed? ---
if git rev-parse --verify --quiet "origin/${BRANCH}" >/dev/null; then
    REMOTE_EXISTS="true"
    UNPUSHED="$(git rev-list --count "origin/${BRANCH}..HEAD")"
else
    REMOTE_EXISTS="false"
    UNPUSHED="0"
fi

# --- Step 3: detect the base branch ---
# Worktree branches (wt/*) always target master. Otherwise use the gh default branch, falling
# back to main when gh is missing or the query fails (mirrors the prose default).
if [[ "$BRANCH" == wt/* ]]; then
    BASE="master"
elif command -v gh >/dev/null 2>&1 &&
    BASE="$(gh repo view --json defaultBranchRef --jq '.defaultBranchRef.name' 2>/dev/null)" &&
    [[ -n "$BASE" ]]; then
    :
else
    BASE="main"
fi

# Prefer the remote base ref for comparisons; fall back to a local branch of that name.
if git rev-parse --verify --quiet "origin/${BASE}" >/dev/null; then
    BASE_REF="origin/${BASE}"
elif git rev-parse --verify --quiet "$BASE" >/dev/null; then
    BASE_REF="$BASE"
else
    BASE_REF="origin/${BASE}"
fi

# --- Step 3: rebase-freshness (deterministic replacement for the eyeball check) ---
if git rev-parse --verify --quiet "$BASE_REF" >/dev/null; then
    BEHIND_BASE="$(git rev-list --count "HEAD..${BASE_REF}")"
    COMMIT_COUNT="$(git rev-list --count "${BASE_REF}..HEAD")"
else
    BEHIND_BASE="0"
    COMMIT_COUNT="0"
fi

# --- Step 4: existing OPEN PR for this branch? (MERGED/CLOSED do not block) ---
EXISTING_PR="false"
EXISTING_PR_URL=""
EXISTING_PR_STATE=""
if command -v gh >/dev/null 2>&1; then
    if pr_json="$(gh pr view --json url,state 2>/dev/null)" && [[ -n "$pr_json" ]]; then
        EXISTING_PR_URL="$(printf '%s' "$pr_json" | jq -r '.url // ""')"
        EXISTING_PR_STATE="$(printf '%s' "$pr_json" | jq -r '.state // ""')"
        if [[ -n "$EXISTING_PR_URL" && "$EXISTING_PR_STATE" == "OPEN" ]]; then
            EXISTING_PR="true"
        else
            # Stale association (e.g. prior land on same wt/* branch) — do not block.
            EXISTING_PR="false"
            EXISTING_PR_URL=""
            EXISTING_PR_STATE=""
        fi
    fi
fi

# --- Plan-final / land-prep gate ------------------------------------------------
# LAND_PREP_SUBJECT_RE: plan-land-prep.sh squash subject (em-dash, explicit version).
# shellcheck disable=SC2034 # used via [[ =~ ]]
LAND_PREP_SUBJECT_RE='^Plan (.+) · Phase ([^ ]+) — land ([0-9]+\.[0-9]+\.[0-9]+)$'

PLAN_FINAL="false"
PLAN_LABEL=""
FINAL_PHASE=""
PROSPECTIVE_VERSION=""
LAND_PREP_REQUIRED="false"
LAND_PREP_PLAN=""
LAND_PREP_FINAL_PHASE=""

# plan_landed_semver <file> — concrete X.Y.Z or empty (placeholder → empty).
plan_landed_semver() {
    sed -n 's/^> \*\*Landed:\*\* *\([0-9][0-9.]*\).*$/\1/p' "$1" |
        grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' | head -n1 || true
}

# phase_tokens <file> — phase tokens in file order (numeric or backtick slug).
phase_tokens() {
    sed -n \
        -e 's/^## Phase `\([^`]*\)`.*/\1/p' \
        -e 's/^## Phase \([0-9][0-9.]*\).*/\1/p' \
        "$1"
}

# last_phase_token <file>
last_phase_token() {
    phase_tokens "$1" | tail -n1
}

# phase_block <file> <token> — fence-aware section body (mirrors plan-import).
phase_block() {
    local file="$1" n="$2"
    if [[ "$n" =~ ^[0-9]([0-9.]*[0-9])?$ || "$n" =~ ^[0-9]+$ ]]; then
        awk -v h="## Phase ${n} " -v bare="## Phase ${n}" '
            BEGIN { fence = 0 }
            /^```/ {
                fence = 1 - fence
                if (inb) print
                next
            }
            !fence && ($0 ~ "^" h "— " || $0 == bare) { inb = 1; print; next }
            inb && !fence && /^## / { inb = 0 }
            inb { print }
        ' "$file"
    else
        awk -v h="## Phase \`${n}\`" '
            BEGIN { fence = 0 }
            /^```/ {
                fence = 1 - fence
                if (inb) print
                next
            }
            !fence && index($0, h) == 1 { inb = 1; print; next }
            inb && !fence && /^## / { inb = 0 }
            inb { print }
        ' "$file"
    fi
}

# phase_checklist_complete <block> — true if ≥1 checklist marker and all [x].
phase_checklist_complete() {
    local block="$1" markers
    markers="$(printf '%s\n' "$block" | grep -oE '^- \[[ x~!]\]' || true)"
    [[ -n "$markers" ]] || return 1
    if grep -qF '[!]' <<<"$markers"; then return 1; fi
    if grep -qF '[~]' <<<"$markers"; then return 1; fi
    if grep -qF '[ ]' <<<"$markers"; then return 1; fi
    return 0
}

# plan_final_phase_complete <file> — last phase checklist is fully [x].
plan_final_phase_complete() {
    local file="$1" last block
    last="$(last_phase_token "$file")"
    [[ -n "$last" ]] || return 1
    block="$(phase_block "$file" "$last")"
    phase_checklist_complete "$block"
}

# Parse land-prep form from HEAD subject (after squash, one reviewable commit).
head_subj="$(git log -1 --format=%s 2>/dev/null || true)"
if [[ "$head_subj" =~ $LAND_PREP_SUBJECT_RE ]]; then
    PLAN_FINAL="true"
    PLAN_LABEL="${BASH_REMATCH[1]}"
    FINAL_PHASE="${BASH_REMATCH[2]}"
    PROSPECTIVE_VERSION="${BASH_REMATCH[3]}"
fi

# If not already a land-prep squash, scan changed plans for final-phase-complete + unstamped.
if [[ "$PLAN_FINAL" != "true" ]] && git rev-parse --verify --quiet "$BASE_REF" >/dev/null; then
    while IFS= read -r rel; do
        [[ -n "$rel" ]] || continue
        [[ "$rel" == plans/*.md ]] || continue
        [[ "$rel" == plans/INDEX.md ]] && continue
        # Only date-slug plan files (not drafts with other names).
        base="$(basename "$rel" .md)"
        [[ "$base" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}- ]] || continue
        [[ -f "$REPO/$rel" ]] || continue
        landed="$(plan_landed_semver "$REPO/$rel")"
        if [[ -n "$landed" ]]; then
            continue
        fi
        if plan_final_phase_complete "$REPO/$rel"; then
            LAND_PREP_REQUIRED="true"
            LAND_PREP_PLAN="$base"
            LAND_PREP_FINAL_PHASE="$(last_phase_token "$REPO/$rel")"
            # First matching plan is enough to halt; list extras in hint via commits.
            break
        fi
    done < <(git diff --name-only "${BASE_REF}..HEAD" -- 'plans/*.md' 2>/dev/null || true)
fi

# --- Emit the verdict ---
echo "BRANCH=${BRANCH}"
echo "REMOTE_EXISTS=${REMOTE_EXISTS}"
echo "UNPUSHED=${UNPUSHED}"
echo "BASE=${BASE}"
echo "BASE_REF=${BASE_REF}"
echo "BEHIND_BASE=${BEHIND_BASE}"
echo "EXISTING_PR=${EXISTING_PR}"
if [[ "$EXISTING_PR" == "true" ]]; then
    echo "EXISTING_PR_URL=${EXISTING_PR_URL}"
    echo "EXISTING_PR_STATE=${EXISTING_PR_STATE}"
fi
echo "COMMIT_COUNT=${COMMIT_COUNT}"
echo "LAND_PREP_REQUIRED=${LAND_PREP_REQUIRED}"
if [[ "$LAND_PREP_REQUIRED" == "true" ]]; then
    echo "LAND_PREP_PLAN=${LAND_PREP_PLAN}"
    echo "LAND_PREP_FINAL_PHASE=${LAND_PREP_FINAL_PHASE}"
    echo "LAND_PREP_HINT=bash .claude/scripts/plan-land-prep.sh --plan ${LAND_PREP_PLAN} --final-phase ${LAND_PREP_FINAL_PHASE}"
fi
echo "PLAN_FINAL=${PLAN_FINAL}"
if [[ "$PLAN_FINAL" == "true" ]]; then
    echo "PLAN_LABEL=${PLAN_LABEL}"
    echo "FINAL_PHASE=${FINAL_PHASE}"
    echo "PROSPECTIVE_VERSION=${PROSPECTIVE_VERSION}"
fi

# --- Step 5: commit material for drafting (the queries; the drafting stays judgment) ---
echo
echo "===COMMITS (oneline, ${BASE_REF}..HEAD)==="
git log --oneline "${BASE_REF}..HEAD" 2>/dev/null || true
echo "===MESSAGES (full, ${BASE_REF}..HEAD)==="
git log --format="%B" "${BASE_REF}..HEAD" 2>/dev/null || true
echo "===RECENT BASE (style reference)==="
git log --oneline -5 "$BASE_REF" 2>/dev/null || true
