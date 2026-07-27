#!/usr/bin/env bash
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
#   Parse the PR title `Plan M · Phase N — <Title>` → M and N (new work; the
#     shared parse-plan-id.sh does NOT parse a PR title).
#   Resolve M → plans/PlanM.md (reuses parse-plan-id.sh for the id→file step
#     when M is Dewey-decimal; letter-suffixed ids are resolved directly).
#   Find the highest-numbered phase in that plan file.
#   IS_PLAN_FINAL=true iff N equals that highest phase number.
#   Branch on the plan file's `> **Release:** <kind>` header (Plan 3.2 D2/D3):
#     header present → land-time path: emit RELEASE=<kind> (the skill then calls
#       tag-release.sh, which computes the version at land from the max tag).
#     header absent  → legacy path: derive VERSION_TAG per the Dewey rule in
#       .claude/PROJECT.md:
#         integer N      → 0.N.0
#         decimal N.M    → 0.N.M
#         letter Na      → 0.N.1, Nb → 0.N.2, …
#
# Usage:
#   plan-final-tag.sh --title "Plan 2.16 · Phase 7 — Commit & Tag"
#   plan-final-tag.sh --plan 2.16 --phase 7
#
# Output (machine-readable, on stdout):
#   PLAN=<M>
#   PHASE=<N>
#   MAX_PHASE=<highest phase in plan file>
#   IS_PLAN_FINAL=true|false
#   RELEASE=<kind>                     # present only when IS_PLAN_FINAL=true AND a
#                                      #   `> **Release:** <kind>` header is present
#   VERSION_TAG=<derived tag>          # present only when IS_PLAN_FINAL=true AND no
#                                      #   Release header is present (legacy path)
#
# Exit codes:
#   0  — verdict emitted (whether or not the phase is plan-final)
#   1  — bad arguments, unparseable title, or missing plan file

usage() {
    echo "Usage: plan-final-tag.sh --title \"Plan M · Phase N — <Title>\"" >&2
    echo "       plan-final-tag.sh --plan M --phase N" >&2
    exit 1
}

REPO="$(git rev-parse --show-toplevel)"
PARSE_PLAN_ID="$REPO/.claude/scripts/parse-plan-id.sh"

PLAN=""
PHASE=""
TITLE=""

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
        *)
            echo "Error: unknown argument '$1'" >&2
            usage
            ;;
    esac
done

# --- Title parsing (new work; parse-plan-id.sh parses a plan id, not a title) ---
# Matches `Plan M · Phase N — <Title>` where the separators are the middle dot
# (U+00B7) and em dash (U+2014). M is a Dewey id with an optional letter suffix;
# N is a Dewey phase number.
if [[ -n "$TITLE" ]]; then
    if [[ "$TITLE" =~ Plan[[:space:]]+([0-9]+(\.[0-9]+)*[a-z]?)[[:space:]]+·[[:space:]]+Phase[[:space:]]+([0-9]+(\.[0-9]+)*) ]]; then
        PLAN="${BASH_REMATCH[1]}"
        PHASE="${BASH_REMATCH[3]}"
    else
        echo "Error: PR title does not match 'Plan M · Phase N — <Title>': $TITLE" >&2
        exit 1
    fi
fi

if [[ -z "$PLAN" || -z "$PHASE" ]]; then
    echo "Error: could not determine plan and phase (need --title or --plan/--phase)" >&2
    usage
fi

# --- Resolve the plan file (reuse parse-plan-id.sh for the Dewey id→file step) ---
if [[ "$PLAN" =~ ^[0-9]+(\.[0-9]+)*$ ]]; then
    plan_file_name="$(bash "$PARSE_PLAN_ID" "$PLAN" | sed -n 's/^PLAN_FILE=//p')"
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

# --- Is-final verdict ---
if [[ "$PHASE" == "$MAX_PHASE" ]]; then
    IS_PLAN_FINAL="true"
else
    IS_PLAN_FINAL="false"
fi

# --- Version-tag derivation (Dewey rule from .claude/PROJECT.md) ---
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

# --- Release-kind header (Plan 3.2 D2): `> **Release:** <kind>` in the plan file ---
# The header is the authority for the land-time bump kind; it rides in the squash
# merge. When present we hand the kind to the caller (tag-release.sh computes the
# concrete version at land). When absent we fall back to the legacy Dewey rule (D3),
# so any in-flight legacy plan — including Plan 3.2 itself — lands unchanged.
read_release_kind() {
    grep -oiE '^>[[:space:]]*\*\*Release:\*\*[[:space:]]*(major|minor|patch)' "$PLAN_FILE" |
        grep -oiE '(major|minor|patch)$' |
        head -1 |
        tr '[:upper:]' '[:lower:]'
}

echo "PLAN=${PLAN}"
echo "PHASE=${PHASE}"
echo "MAX_PHASE=${MAX_PHASE}"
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
