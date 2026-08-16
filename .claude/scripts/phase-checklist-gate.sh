#!/usr/bin/env bash
# when: you need to check whether all checklist items in a plan phase are marked complete —
#   the deterministic gate phase-review uses to distinguish a fully-checked phase from one
#   that still has bare `- [ ]` items, replacing the LLM-as-checker anti-pattern with an
#   awk-based truth test.
# usage: phase-checklist-gate.sh <plan-file-path> <phase-id>
# portability: any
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
# phase-checklist-gate.sh — exit 0 when all checklist items are complete; exit 1 when any remain.
#
# Extracts the checklist block for the target "## Phase <phase-id>" section (up to the next
# "## Phase" heading or end of file) and counts bare "- [ ]" items (not "[x]", "[~]", "[!]").
#
# Emits structured key=value output:
#   COMPLETE=yes           (if exit 0 — all items complete or no checklist items)
#   COMPLETE=no            (if exit 1 — at least one bare [ ] item remains)
#   INCOMPLETE_ITEM=...    (one line per incomplete item, when exit 1)
#
# "[~]" and "[!]" are treated as complete and never trigger a FAIL.
#
# Args:
#   $1 — plan-file-path  (e.g. /path/to/repo/plans/2026-08-09-example.md; absolute path required)
#   $2 — phase-id        (e.g. 1  or  phase-2  or  1.2)
#
# Exit codes:
#   0 — all checklist items complete (or no checklist items found in section)
#   1 — at least one bare [ ] item remains, file not found, section not found, or wrong args

usage() {
    echo "usage: phase-checklist-gate.sh <plan-file-path> <phase-id>" >&2
    exit 1
}

[[ $# -eq 2 ]] || usage

PLAN_FILE="$1"
PHASE_ID="$2"

[[ -n "$PLAN_FILE" ]] || usage
[[ -n "$PHASE_ID" ]] || usage

# Verify the plan file exists.
if [[ ! -f "$PLAN_FILE" ]]; then
    echo "ERROR: plan file not found: ${PLAN_FILE}" >&2
    exit 1
fi

# Use awk to:
#   1. Find the line matching "## Phase <phase-id>" (handles both bare numbers and
#      backtick-quoted slugs like `phase-2`).
#   2. Collect lines from there until the next "## Phase" heading or EOF.
#   3. Print only "- [ ]" lines (bare incomplete items).
#
# The phase-id match is flexible:
#   - Bare number:   "## Phase 2"       → phase_id="2"
#   - Backtick slug: "## Phase `phase-2`" → phase_id="2" or "phase-2"
#   - Hyphen slug:   "## Phase phase-2" → phase_id="2" or "phase-2"
# After stripping backticks, we match the heading if it contains either
# "## Phase <phase_id>" or "## Phase phase-<phase_id>" (for numeric ids),
# so callers can pass the bare ordinal "1" even when the file uses `phase-1`.

INCOMPLETE_ITEMS="$(awk -v phase_id="${PHASE_ID}" '
    BEGIN { in_section = 0 }
    /^## Phase / {
        if (in_section) {
            # Hit the next "## Phase" line — stop collecting.
            exit
        }
        # Check whether this heading matches the target phase_id.
        # Strip backticks from the heading for a clean comparison.
        heading = $0
        gsub(/`/, "", heading)
        if (heading ~ ("## Phase " phase_id "([^0-9]|$)") ||
            heading ~ ("## Phase phase-" phase_id "([^0-9]|$)")) {
            in_section = 1
        }
        next
    }
    in_section && /^- \[ \]/ { print }
' "$PLAN_FILE" || true)"

# Detect whether the section was found at all by checking for the heading.
SECTION_FOUND="$(awk -v phase_id="${PHASE_ID}" '
    /^## Phase / {
        heading = $0
        gsub(/`/, "", heading)
        if (heading ~ ("## Phase " phase_id "([^0-9]|$)") ||
            heading ~ ("## Phase phase-" phase_id "([^0-9]|$)")) {
            print "yes"
            exit
        }
    }
' "$PLAN_FILE" || true)"

if [[ -z "$SECTION_FOUND" ]]; then
    echo "ERROR: phase section not found for phase-id '${PHASE_ID}' in ${PLAN_FILE}" >&2
    exit 1
fi

# Report results.
if [[ -z "$INCOMPLETE_ITEMS" ]]; then
    echo "COMPLETE=yes"
    exit 0
fi

echo "COMPLETE=no"
while IFS= read -r item; do
    echo "INCOMPLETE_ITEM=${item}"
done <<<"$INCOMPLETE_ITEMS"
exit 1
