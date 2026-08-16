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

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source-path=SCRIPTDIR source=lib/plan-final-tag-lib.sh
source "$SCRIPT_DIR/lib/plan-final-tag-lib.sh"

REPO="$(git rev-parse --show-toplevel)"
PARSE_PLAN_ID="$REPO/.claude/scripts/parse-plan-id.sh"
# shellcheck source-path=SCRIPTDIR source=../../../scripts/lib/gitbug-store-lock.sh
# shellcheck disable=SC1091
source "$SCRIPT_DIR/../../../scripts/lib/gitbug-store-lock.sh"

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

# Title parsing: date-slug first so a slug is not truncated to Dewey digits.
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
if [[ "$STAMP_LANDED" == true && -z "$VERSION" ]]; then
    echo "Error: --stamp-landed requires --version X.Y.Z" >&2
    usage
fi
if [[ -z "$PHASE" && "$TITLE_FORM" != "plan-level" && "$STAMP_LANDED" != true ]]; then
    echo "Error: could not determine phase (need --title or --plan/--phase)" >&2
    usage
fi

plan_file_name="$(resolve_plan_file_name)" || exit 1
PLAN_FILE="$REPO/plans/$plan_file_name"
if [[ ! -f "$PLAN_FILE" ]]; then
    echo "Error: plan file not found: $PLAN_FILE" >&2
    exit 1
fi

if [[ "$STAMP_LANDED" == true ]]; then
    run_stamp_landed || exit 1
    exit 0
fi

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

if [[ "$TITLE_FORM" == "plan-level" ]]; then
    PHASE="$MAX_PHASE"
fi

if [[ "$PHASE" == "$MAX_PHASE" ]]; then
    IS_PLAN_FINAL="true"
else
    IS_PLAN_FINAL="false"
fi

PLAN_LABEL="${plan_file_name%.md}"
emit_verdict
