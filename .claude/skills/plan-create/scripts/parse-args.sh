#!/usr/bin/env bash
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
# Parse plan identifier, description, and release kind from plan-create arguments.
# Plan 3.8: new plans are minted as DATE-SLUG labels; a Dewey id is still accepted
# for back-compat (dual-form invocation).
#
# Accepts:  TITLE-OR-DEWEY ["description"] [--release major|minor|patch] [--allow-dewey]
#   TITLE-OR-DEWEY
#     - a plan TITLE (any string) → minted as a date-slug label
#       $(date -u +%F)-$(slugify "TITLE"), e.g. 2026-07-27-affine-traversal.
#       If plans/<slug>.md already exists (same-day + same-title clash, D5),
#       a -2, -3, … suffix is appended until the target file is free.
#     - a Dewey-decimal id (3, 2.2, 4a) → BLOCKED by default (Plan
#       2026-07-29 Phase 6, D4). Plan 3.8 D6 made 3.8 the Dewey→date-slug
#       boundary: every plan after it is born a date-slug. Supplying a Dewey
#       label for a NEW plan now exits 2 with a message steering the author to
#       a date-slug. The dual-form RESOLVERS are untouched — historical Dewey
#       labels (e.g. the immutable `plan: Plan3.8` tag trailer) still resolve.
#   description   optional quoted string (must be asked if omitted).
#   --release     optional bump kind; default patch. Validated against major|minor|patch.
#   --allow-dewey escape hatch for the rare legitimate case (resurrecting an
#                 in-flight historical Dewey plan): keeps the deprecated Dewey
#                 authoring path.
#
# The version is NEVER derived from the plan label. Plan labels are date-slugs
# (or, deprecated, Dewey); the concrete semver version is computed at land time
# from the declared release kind (see Plan 3.2, D1/D4). This script only records
# the declared kind.
#
# Prints:  PLAN=...  PLAN_DIR=plans  FILE=plans/<label>.md  RELEASE=<kind>  DESCRIPTION=...
#   For a date-slug label FILE=plans/<slug>.md; for a Dewey label FILE=plans/Plan<N>.md.
# Exits 0 on success, 1 on parse failure.

REPO=$(git rev-parse --show-toplevel)
# Resolve the shared slug/resolver helper relative to THIS script's location
# (…/.claude/skills/plan-create/scripts/ → …/.claude/scripts/), not via $REPO —
# the collision check below uses $REPO's plans/ dir, but the helper always lives
# alongside the checked-out skill tree.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PARSE_PLAN_ID="$SCRIPT_DIR/../../../scripts/parse-plan-id.sh"

DEWEY_INT='^[0-9]+$'
DEWEY_DEC='^([0-9]+)\.([0-9]+)$'
DEWEY_LET='^([0-9]+)([a-z])$'

usage() {
    echo "Usage: parse-args.sh TITLE-OR-DEWEY [\"description\"] [--release major|minor|patch] [--allow-dewey]" >&2
    echo "  e.g. parse-args.sh \"Add traversals\"                    → PLAN=<date>-add-traversals" >&2
    echo "  e.g. parse-args.sh \"Affine traversal\" --release patch  → PLAN=<date>-affine-traversal" >&2
    echo "  e.g. parse-args.sh 2.2 --allow-dewey                   → PLAN=2.2 (Dewey, deprecated)" >&2
    exit 1
}

RELEASE="patch"
ALLOW_DEWEY=0
POSITIONAL=()

while [ $# -gt 0 ]; do
    case "$1" in
        --release)
            RELEASE="${2:-}"
            shift 2
            ;;
        --allow-dewey)
            ALLOW_DEWEY=1
            shift
            ;;
        *)
            POSITIONAL+=("$1")
            shift
            ;;
    esac
done

case "$RELEASE" in
    major | minor | patch) ;;
    *)
        echo "Error: --release must be major|minor|patch" >&2
        usage
        ;;
esac

if [ "${#POSITIONAL[@]}" -lt 1 ] || [ "${#POSITIONAL[@]}" -gt 2 ]; then
    echo "Error: expected 1 or 2 positional arguments, got ${#POSITIONAL[@]}" >&2
    usage
fi

PLAN_RAW="${POSITIONAL[0]}"
DESCRIPTION="${POSITIONAL[1]:-}"

PLAN_DIR="plans"

if [[ "$PLAN_RAW" =~ $DEWEY_INT || "$PLAN_RAW" =~ $DEWEY_DEC || "$PLAN_RAW" =~ $DEWEY_LET ]]; then
    # Dewey-decimal label. Plan 3.8 D6 made 3.8 the last plan born under the
    # Dewey scheme; every later plan is a date-slug. Block a Dewey label for a
    # NEW plan (Plan 2026-07-29 Phase 6, D4) unless --allow-dewey is passed.
    # This guard fires at AUTHORING only; the dual-form resolvers are untouched,
    # so historical Dewey references still resolve (regression contract).
    if [ "$ALLOW_DEWEY" -ne 1 ]; then
        echo "Error: '${PLAN_RAW}' is a Dewey-decimal label. Plan 3.8 was the" >&2
        echo "       Dewey→date-slug boundary (D6): new plans must be date-slugs." >&2
        echo "       Pass a plan TITLE instead — it is minted as" >&2
        echo "       $(date -u +%F)-<kebab-title>. Use --allow-dewey only to" >&2
        echo "       resurrect an in-flight historical Dewey plan." >&2
        exit 2
    fi
    PLAN="$PLAN_RAW"
    FILE="${PLAN_DIR}/Plan${PLAN}.md"
else
    # Any other string is a plan TITLE → mint a date-slug label (D1/D5).
    slug_title="$(/opt/homebrew/bin/bash "$PARSE_PLAN_ID" --slugify "$PLAN_RAW")"
    if [ -z "$slug_title" ]; then
        echo "Error: title '${PLAN_RAW}' produced an empty slug" >&2
        usage
    fi
    base="$(date -u +%F)-${slug_title}"
    PLAN="$base"
    # Same-day + same-title clash → append -2, -3, … until the file is free (D5).
    suffix=2
    while [ -e "${REPO}/${PLAN_DIR}/${PLAN}.md" ]; do
        PLAN="${base}-${suffix}"
        suffix=$((suffix + 1))
    done
    FILE="${PLAN_DIR}/${PLAN}.md"
fi

echo "PLAN=${PLAN}"
echo "PLAN_DIR=${PLAN_DIR}"
echo "FILE=${FILE}"
echo "RELEASE=${RELEASE}"
echo "DESCRIPTION=${DESCRIPTION}"
