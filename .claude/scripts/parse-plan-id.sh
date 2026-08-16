#!/usr/bin/env bash
# when: you have a plan identifier (Dewey `N.M` or a date-slug label) and need its bare plan
#   file name, or you need the shared title→kebab slugify rule; the dual-form resolver every
#   plan-tracking script reuses so the parse lives in one place.
# usage: parse-plan-id.sh <plan-id>   (or: parse-plan-id.sh --slugify <title>)
# portability: any
# approved: yes
# Resolve a plan identifier to a plan file name — dual-form (Plan 3.8).
#
# Two mutually-exclusive, anchored label forms are accepted:
#   Dewey (deprecated):  N | N.M | N.M.P   (e.g. 2, 2.1, 2.1.3 → PlanN.md)
#   Date-slug:           YYYY-MM-DD-<kebab> (e.g. 2026-07-27-affine-traversal → <slug>.md)
#
# Prints two lines:  PLAN=...  then  PLAN_FILE=...
# PLAN_FILE is the BARE filename (no plans/ prefix) — every caller
# (plan-final-tag.sh, plan-review/SKILL.md) prepends plans/ itself, so
# emitting a prefixed value would double-prefix to plans/plans/… and break them.
# Exits 0 on success, 1 on parse failure.
#
# A --slugify mode exposes the deterministic title→kebab rule reused by the
# plan-create generator (Phase 2) and the retrofit mapper (Phase 5):
#   parse-plan-id.sh --slugify "Affine Traversal!"   → affine-traversal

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

# slugify <title>
# Lowercase, replace every run of non-alphanumeric characters with a single
# hyphen, and trim leading/trailing hyphens.
slugify() {
    local s="$1"
    s="$(printf '%s' "$s" | tr '[:upper:]' '[:lower:]')"
    s="$(printf '%s' "$s" | sed -E 's/[^a-z0-9]+/-/g; s/^-+//; s/-+$//')"
    printf '%s' "$s"
}

usage() {
    echo "Usage: parse-plan-id.sh <plan-id>" >&2
    echo "       parse-plan-id.sh --slugify <title>" >&2
    echo "  e.g. parse-plan-id.sh 2                          → PLAN=2,   PLAN_FILE=Plan2.md" >&2
    echo "  e.g. parse-plan-id.sh 2.1                        → PLAN=2.1, PLAN_FILE=Plan2.1.md" >&2
    echo "  e.g. parse-plan-id.sh 2026-07-27-affine-traversal → PLAN=…,  PLAN_FILE=<slug>.md" >&2
    echo "  e.g. parse-plan-id.sh --slugify 'Affine Traversal' → affine-traversal" >&2
    exit 1
}

if [[ "${1:-}" == "--slugify" ]]; then
    if [ $# -ne 2 ]; then
        echo "Error: --slugify expects exactly 1 title argument, got $(($# - 1))" >&2
        usage
    fi
    slugify "$2"
    exit 0
fi

if [ $# -ne 1 ]; then
    echo "Error: expected exactly 1 argument, got $#" >&2
    usage
fi

if [[ "$1" =~ ^[0-9]+(\.[0-9]+)*$ ]]; then
    # Dewey-decimal label (deprecated; still resolves).
    PLAN="$1"
    PLAN_FILE="Plan${PLAN}.md"
elif [[ "$1" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9-]+$ ]]; then
    # Date-slug label — the file name IS the label.
    PLAN="$1"
    PLAN_FILE="${PLAN}.md"
else
    echo "Error: plan id must be a Dewey-decimal number (e.g. 2, 2.1) or a" >&2
    echo "       date-slug (e.g. 2026-07-27-affine-traversal)" >&2
    usage
fi

echo "PLAN=${PLAN}"
echo "PLAN_FILE=${PLAN_FILE}"
