#!/opt/homebrew/bin/bash
set -euo pipefail
# plan-final-tag.sh — the deterministic plan-final detection + version-tag
# derivation for gh-pr-merge Step 3.
#
# Extracted from gh-pr-merge SKILL.md (Plan 2.16 Phase 3). Behavior-preserving:
# this script performs only the pure-mechanism derivation that Step 3 described.
# The disqualifiers stay in the skill — the actual `git tag`, the squash merge,
# and any user consent are NOT here; this script only reports a verdict the skill
# then acts on.
#
#   Parse the PR title (new work; the shared parse-plan-id.sh does NOT parse a
#     PR title). Two forms are accepted:
#       phase-level  `Plan M · Phase N — <Title>`   → M and N directly.
#       plan-level   `Plan M — <Title> (VERSION)`   → M; a whole-plan landing PR
#         (drafted by plan-implement's final-phase step via gh-pr-create) is
#         inherently the plan-final merge, so N is resolved to the plan's max
#         phase below. This form is why gh-pr-merge no longer silently drops the
#         release tag when the PR carries a plan-level title (bug 9bdba6a).
#   Resolve M → plans/PlanM.md (reuses parse-plan-id.sh for the id→file step
#     when M is Dewey-decimal; letter-suffixed ids are resolved directly).
#   Find the highest-numbered phase in that plan file.
#   IS_PLAN_FINAL=true iff N equals that highest phase number (always true for a
#     plan-level title).
#   Branch on the plan file's `> **Release:** <kind>` header (Plan 3.2 D2/D3):
#     header present → land-time path: emit RELEASE=<kind> (the skill then calls
#       tag-release.sh, which computes the version at land from the max tag).
#     header absent  → legacy path: derive VERSION_TAG per the Dewey rule in
#       [[Development/Plan-Numbering]] (wiki):
#         integer N      → 0.N.0
#         decimal N.M    → 0.N.M
#         letter Na      → 0.N.1, Nb → 0.N.2, …
#
# Usage:
#   plan-final-tag.sh --title "Plan 2.16 · Phase 7 — Commit & Tag"
#   plan-final-tag.sh --title "Plan 3.1 — non-copyable .borrowed @GADT families (0.3.1)"
#   plan-final-tag.sh --plan 2.16 --phase 7
#   plan-final-tag.sh --stamp-landed --plan <label> --version X.Y.Z   (plan→tag binding)
#
# Live land path: only --stamp-landed is invoked (plan-land-prep / plan-tag-on-merge).
# --title remains for dual-form / historical VERSION_TAG derivation and fixtures
# (bug 29cd2d3) — do not prune until a deliberate dual-form retirement plan says so.
#
# --stamp-landed mode (Plan 3.8 D2, plan→tag direction): resolve the plan file for
# <label> and write/replace `> **Landed:** X.Y.Z` immediately beneath its
# `> **Release:** <kind>` header line. The stamp is IDEMPOTENT — a re-run leaves
# exactly one Landed line — so the concrete landed version is recorded in the plan
# body itself, mirroring the `plan:` trailer tag-release.sh writes into the tag.
#
# Output (machine-readable, on stdout):
#   PLAN=<M>
#   PLAN_LABEL=<plan-file stem: PlanN for Dewey, the slug for a date-slug>
#   PHASE=<N>
#   MAX_PHASE=<highest phase in plan file>
#   TITLE_FORM=phase-level|plan-level|explicit    # how PLAN/PHASE were resolved
#   IS_PLAN_FINAL=true|false
#   RELEASE=<kind>                     # present only when IS_PLAN_FINAL=true AND a
#                                      #   `> **Release:** <kind>` header is present
#   VERSION_TAG=<derived tag>          # present only when IS_PLAN_FINAL=true AND no
#                                      #   Release header is present (legacy path)
#
# Exit codes:
#   0  — verdict emitted (whether or not the phase is plan-final)
#   1  — bad arguments, missing plan file, or underivable tag
#   2  — PR title matched neither accepted form (UNPARSEABLE). The caller MUST
#        halt/warn on this — never treat it as "not plan-final" and proceed, or a
#        release tag is silently dropped.

usage() {
    echo "Usage: plan-final-tag.sh --title \"Plan M · Phase N — <Title>\"" >&2
    echo "       plan-final-tag.sh --plan M --phase N" >&2
    echo "       plan-final-tag.sh --stamp-landed --plan M --version X.Y.Z" >&2
    exit 1
}

# stamp_landed <plan-file> <version>
# Write/replace `> **Landed:** <version>` immediately beneath the plan file's
# `> **Release:** <kind>` header line. Idempotent: an existing `> **Landed:**`
# line (the `_assigned at land_` placeholder or a prior stamp) is replaced in
# place; otherwise the line is inserted right after the Release header. Requires
# a `> **Release:**` line — that is the anchor the template guarantees.
stamp_landed() {
    local file="$1" version="$2"
    grep -qE '^>[[:space:]]*\*\*Release:\*\*' "$file" || {
        echo "Error: no '> **Release:**' header in $file to anchor the Landed stamp" >&2
        return 1
    }
    local stamp="> **Landed:** ${version}"
    local tmp
    tmp="$(mktemp)"
    awk -v stamp="$stamp" '
        /^>[[:space:]]*\*\*Landed:\*\*/ { next }            # drop any existing Landed line
        { print }
        /^>[[:space:]]*\*\*Release:\*\*/ { print stamp }    # insert fresh stamp after Release
    ' "$file" >"$tmp"
    mv "$tmp" "$file"
}

REPO="$(git rev-parse --show-toplevel)"
PARSE_PLAN_ID="$REPO/.claude/scripts/parse-plan-id.sh"

# Every git-bug store access (the landed: label write and the release: label read
# below) serializes on the ONE shared store lock: git-bug 0.10.1's read path blocks
# under concurrent store access, so an unlocked call here running against a
# concurrent plan-bug.sh write can deadlock (Plan
# 2026-07-29-verified-git-bug-store-migration-and-mechanical-land, Phase 1; bug
# 809dfaf). Each call is wrapped individually — this script holds no outer lock, so
# there is no re-wrap / self-deadlock.
# shellcheck source-path=SCRIPTDIR source=../../../scripts/lib/gitbug-store-lock.sh
# shellcheck disable=SC1091  # sourced helper is followed under -x; plain gate cannot open it
source "$REPO/.claude/scripts/lib/gitbug-store-lock.sh"

PLAN=""
PHASE=""
TITLE=""
VERSION=""
STAMP_LANDED=false

while [[ $# -gt 0 ]]; do
    case "$1" in
        --title)
            TITLE="${2:-}"
            shift 2
            ;;
        --plan)
            PLAN="${2:-}"
            shift 2
            ;;
        --phase)
            PHASE="${2:-}"
            shift 2
            ;;
        --version)
            VERSION="${2:-}"
            shift 2
            ;;
        --stamp-landed)
            STAMP_LANDED=true
            shift
            ;;
        *)
            echo "Error: unknown argument '$1'" >&2
            usage
            ;;
    esac
done

# --- Title parsing (new work; parse-plan-id.sh parses a plan id, not a title) ---
# Two accepted forms; M is a plan label in EITHER form (Plan 3.8 dual-form):
#   Dewey (deprecated): `[0-9]+(\.[0-9]+)*` with an optional `[a-z]` letter suffix.
#   Date-slug:          `[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9-]+`.
# The label alternation lists the date-slug branch FIRST: both forms begin with
# digits, and a slug (`2026-07-27-…`) must not be truncated to the Dewey `2026`.
#   phase-level  `Plan M · Phase N — <Title>`  — middle dot U+00B7, em dash U+2014.
#   plan-level   `Plan M — <Title> (VERSION)`  — whole-plan landing PR; carries no
#     phase number, so N is resolved to the plan's max phase after the plan file
#     is read (a whole-plan landing IS the plan-final merge).
# Try phase-level first (its ` · Phase N ` is the discriminator), then plan-level.
# A title matching NEITHER is unparseable → exit 2 so the caller halts instead of
# silently proceeding as "not plan-final" and dropping the release tag.
label='([0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9-]+|[0-9]+(\.[0-9]+)*[a-z]?)'
TITLE_FORM="explicit"
if [[ -n "$TITLE" ]]; then
    if [[ "$TITLE" =~ Plan[[:space:]]+${label}[[:space:]]+·[[:space:]]+Phase[[:space:]]+([0-9]+(\.[0-9]+)*) ]]; then
        PLAN="${BASH_REMATCH[1]}"
        PHASE="${BASH_REMATCH[3]}"
        TITLE_FORM="phase-level"
    elif [[ "$TITLE" =~ ^Plan[[:space:]]+${label}[[:space:]]+— ]]; then
        PLAN="${BASH_REMATCH[1]}"
        TITLE_FORM="plan-level"
    else
        echo "Error: PR title matches neither 'Plan M · Phase N — <Title>' nor 'Plan M — <Title>': $TITLE" >&2
        exit 2
    fi
fi

if [[ -z "$PLAN" ]]; then
    echo "Error: could not determine plan id (need --title or --plan/--phase)" >&2
    usage
fi
# --stamp-landed needs only the label + version — no phase, no is-final verdict.
if [[ "$STAMP_LANDED" == true && -z "$VERSION" ]]; then
    echo "Error: --stamp-landed requires --version X.Y.Z" >&2
    usage
fi
# A phase number is required for every path except a plan-level title (phase
# resolved to the plan's max phase after the plan file is read) and --stamp-landed
# (which needs no phase at all).
if [[ -z "$PHASE" && "$TITLE_FORM" != "plan-level" && "$STAMP_LANDED" != true ]]; then
    echo "Error: could not determine phase (need --title or --plan/--phase)" >&2
    usage
fi

# --- Resolve the plan file (reuse the dual-form parse-plan-id.sh for id→file) ---
# parse-plan-id.sh (Plan 3.8) resolves BOTH a Dewey id → PlanN.md and a date-slug
# → <slug>.md, so route each through it. Letter-suffixed ids (4a) are not a form
# parse-plan-id.sh accepts, so resolve those directly.
if [[ "$PLAN" =~ ^[0-9]+(\.[0-9]+)*$ || "$PLAN" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9-]+$ ]]; then
    plan_file_name="$(/opt/homebrew/bin/bash "$PARSE_PLAN_ID" "$PLAN" | sed -n 's/^PLAN_FILE=//p')"
elif [[ "$PLAN" =~ ^([0-9]+)([a-z])$ ]]; then
    # Letter-suffixed ids (e.g. 4a) are not Dewey-decimal; resolve directly.
    plan_file_name="Plan${PLAN}.md"
else
    echo "Error: unrecognized plan id form: $PLAN" >&2
    exit 1
fi

PLAN_FILE="$REPO/plans/$plan_file_name"
if [[ ! -f "$PLAN_FILE" ]]; then
    echo "Error: plan file not found: $PLAN_FILE" >&2
    exit 1
fi

# stamp_landed_label <bug-id> <version> — idempotent plan→tag label write
# (Plan 2026-07-30-land-path-hardening Phase 5 / c43fb6b). Remove every prior
# `landed:*` label that is not the target, then add the target if missing — so a
# re-stamp (or a drift correction to a new version) never accumulates duplicate
# `landed:` labels. Uses with_gitbug_lock for the write-retry wrapper (same recipe
# as plan-bug.sh's landed: writer) under with_store_lock for the store flock.
stamp_landed_label() {
    local bug_id="$1" version="$2"
    local landed_label prior has_target=false
    landed_label="$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-labels.sh" emit landed "$version")" ||
        {
            echo "Error: '$version' is not a valid semver for a landed: label" >&2
            return 1
        }
    # Read current landed:* labels under the store lock (git-bug 0.10.1 read path).
    local priors=()
    while IFS= read -r prior; do
        [[ -n "$prior" ]] && priors+=("$prior")
    done < <(
        with_store_lock git bug bug show "$bug_id" --format json 2>/dev/null |
            jq -r '.labels[]? | select(startswith("landed:"))' || true
    )
    for prior in "${priors[@]+"${priors[@]}"}"; do
        if [[ "$prior" == "$landed_label" ]]; then
            has_target=true
            continue
        fi
        # Drop stale/duplicate landed: labels before writing the target.
        with_store_lock with_gitbug_lock git bug bug label rm "$bug_id" "$prior" || true
    done
    if [[ "$has_target" != true ]]; then
        with_store_lock with_gitbug_lock git bug bug label new "$bug_id" "$landed_label" || true
    fi
    return 0
}

# --- --stamp-landed: write the plan→tag binding, then exit (no is-final path) ---
# The plan→tag binding lives in TWO places after cutover (D7): the `landed:` label
# on the plan-bug (authoritative) and the `> **Landed:**` file header (the
# reversible projection half). Stamp the label when a plan-bug exists; always keep
# the file header current so a rollback to the file path stays lossless (D9).
if [[ "$STAMP_LANDED" == true ]]; then
    resolve="$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-resolve.sh" "$PLAN" 2>/dev/null || true)"
    landed_source="$(sed -n 's/^SOURCE=//p' <<<"$resolve")"
    landed_bug_id="$(sed -n 's/^PLAN_BUG_ID=//p' <<<"$resolve")"
    if [[ "$landed_source" == "gitbug" && -n "$landed_bug_id" ]]; then
        stamp_landed_label "$landed_bug_id" "$VERSION" || exit 1
    fi
    stamp_landed "$PLAN_FILE" "$VERSION"
    echo "LANDED_STAMPED=${VERSION}"
    echo "PLAN_FILE=${PLAN_FILE}"
    exit 0
fi

# --- Find the highest-numbered phase (## Phase N — …) ---
# Dewey phase numbers sort numerically; sort -V gives the correct max for both
# integer (7) and interpolated decimal (1.2) phases.
MAX_PHASE="$(
    grep -oE '^##[[:space:]]+Phase[[:space:]]+[0-9]+(\.[0-9]+)*' "$PLAN_FILE" |
        grep -oE '[0-9]+(\.[0-9]+)*$' |
        sort -V |
        tail -1
)"

if [[ -z "$MAX_PHASE" ]]; then
    echo "Error: no '## Phase N' headers found in $PLAN_FILE" >&2
    exit 1
fi

# A plan-level title names no phase; a whole-plan landing completes the plan, so
# treat its max phase as the phase under merge → IS_PLAN_FINAL below is true.
if [[ "$TITLE_FORM" == "plan-level" ]]; then
    PHASE="$MAX_PHASE"
fi

# --- Is-final verdict ---
if [[ "$PHASE" == "$MAX_PHASE" ]]; then
    IS_PLAN_FINAL="true"
else
    IS_PLAN_FINAL="false"
fi

# --- Version-tag derivation (Dewey rule from [[Development/Plan-Numbering]] wiki) ---
derive_version_tag() {
    local id="$1"
    if [[ "$id" =~ ^[0-9]+$ ]]; then
        # Integer N → 0.N.0
        echo "0.${id}.0"
    elif [[ "$id" =~ ^[0-9]+\.[0-9]+$ ]]; then
        # Decimal N.M → 0.N.M
        echo "0.${id}"
    elif [[ "$id" =~ ^([0-9]+)([a-z])$ ]]; then
        # Letter suffix Na → 0.N.1, Nb → 0.N.2, …
        local n="${BASH_REMATCH[1]}"
        local letter="${BASH_REMATCH[2]}"
        local ord
        ord=$(printf '%d' "'$letter")
        local index=$((ord - 96)) # 'a' → 1, 'b' → 2, …
        echo "0.${n}.${index}"
    else
        echo "Error: cannot derive a version tag for plan id: $id" >&2
        return 1
    fi
}

# --- Release kind: the `release:` LABEL, header fallback (Plan 3.2 D2 → CRDT D7) ---
# Post-cutover (Plan 2026-07-28-plans-as-a-git-bug-backed-crdt-dag, Phase 5) the
# release kind is a `release:<kind>` label on the plan-bug — the authoritative
# land-time input. When a plan-bug exists (plan-resolve.sh SOURCE=gitbug), read
# the label; otherwise fall back to the plan file's `> **Release:**` header, which
# still rides the squash merge for any not-yet-imported plan (the reversible D9
# path). Header-absent then falls to the legacy Dewey rule below, unchanged.
#
# _read_release_label <bug-id> — the raw git-bug read, factored out so it runs
# under with_store_lock. The jq parse is pure and stays inside the locked unit
# (mirrors plan-cutover.sh:_read_kind_plan_count). Never called except through the
# lock wrapper below.
_read_release_label() {
    git bug bug show "$1" --format json 2>/dev/null |
        jq -r '.labels[]? | select(startswith("release:")) | sub("^release:"; "")' |
        head -n1
}
read_release_kind() {
    local resolve source bug_id kind
    resolve="$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-resolve.sh" "$PLAN" 2>/dev/null || true)"
    source="$(sed -n 's/^SOURCE=//p' <<<"$resolve")"
    bug_id="$(sed -n 's/^PLAN_BUG_ID=//p' <<<"$resolve")"
    if [[ "$source" == "gitbug" && -n "$bug_id" ]]; then
        kind="$(with_store_lock _read_release_label "$bug_id")"
        if [[ "$kind" =~ ^(major|minor|patch)$ ]]; then
            printf '%s' "$kind"
            return 0
        fi
    fi
    # Header fallback (un-imported plan): `> **Release:** <kind>` in the plan file.
    grep -oiE '^>[[:space:]]*\*\*Release:\*\*[[:space:]]*(major|minor|patch)' "$PLAN_FILE" |
        grep -oiE '(major|minor|patch)$' |
        head -1 |
        tr '[:upper:]' '[:lower:]'
}

# PLAN_LABEL is the plan-file stem (Dewey → PlanN, slug → the slug), the canonical
# label the land-time binding writes: tag-release.sh's `plan:` trailer (tag→plan)
# and the --stamp-landed --plan argument (plan→tag) both consume it. Deriving it
# here keeps the id→label mapping deterministic and in one place (Plan 3.8 D2).
PLAN_LABEL="${plan_file_name%.md}"

echo "PLAN=${PLAN}"
echo "PLAN_LABEL=${PLAN_LABEL}"
echo "PHASE=${PHASE}"
echo "MAX_PHASE=${MAX_PHASE}"
echo "TITLE_FORM=${TITLE_FORM}"
echo "IS_PLAN_FINAL=${IS_PLAN_FINAL}"

if [[ "$IS_PLAN_FINAL" == "true" ]]; then
    RELEASE="$(read_release_kind || true)"
    if [[ -n "$RELEASE" ]]; then
        # Land-time path: the skill calls tag-release.sh --bump "$RELEASE".
        echo "RELEASE=${RELEASE}"
    else
        # Legacy path: derive the version from the plan id (D3).
        VERSION_TAG="$(derive_version_tag "$PLAN")"
        echo "VERSION_TAG=${VERSION_TAG}"
    fi
fi
