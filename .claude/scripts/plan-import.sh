#!/usr/bin/env bash
# when: you are running (or debugging) the one-time additive migration of file-based plans into
#   git-bug — create plan-bugs from plans/*.md, retro-label existing real bugs, or prove the
#   file↔projection round-trip; the low-level steps plan-cutover.sh orchestrates.
# usage: plan-import.sh {import|retro-label|round-trip} [args…]   (import supports --dry-run)
# portability: any
# approved: yes
# plan-import.sh — the MIGRATION path: import existing plans/*.md into plan-bugs
# and retro-label existing real bugs, then prove the round-trip
# (Plan 2026-07-28-plans-as-a-git-bug-backed-crdt-dag, Phase 4).
#
# This is a one-time, ADDITIVE, idempotent migration (Decision Log D9): it CREATES
# git-bug plan-bugs from the file-based plans but LEAVES every plans/*.md, the
# .claude/progress/* ledger, and the hand-maintained INDEX.md in place. The file
# path stays the rollback surface until the Phase 5 cutover gate is passed. Nothing
# here removes or overwrites a file-based tracking artifact.
#
# Three subcommands, mirroring the three Phase-4 steps:
#
#   import        — plans/*.md → plan-bugs via plan-bug.sh (idempotent; --dry-run)
#   retro-label   — stamp kind:bug on every existing kind-less real bug (idempotent)
#   round-trip    — semantically diff each imported bug's projection against its
#                   original plans/*.md; this is the pre-cutover gate feeding Phase 5
#
# All git-bug orchestration is delegated to plan-bug.sh (the write path) and
# plan-project.sh (the read path) — this script owns only the file→bug parsing,
# the kind:bug retro-label, and the round-trip comparison. The grammar single-source
# stays plan-labels.sh (never re-implemented here).
#
# Encoding uses labels + comments + status only — no git-bug metadata-set (D4).
#
# Usage
# -----
#   plan-import.sh import [--dry-run] [--file <plans/x.md>]
#       → import every plans/*.md (or just --file) into a plan-bug: kind:plan,
#         slug: (from the file name), release:/type: inferred, one phase-comment
#         per `## Phase N` section, and a phase/<node>:<state> label derived from
#         each section's checklist markers. Idempotent per slug: a re-run that
#         finds a plan-bug already carrying slug:<slug> is a no-op on that plan.
#         --dry-run prints the plan (slug, release, type, per-phase node/deps/state)
#         and a count, writing nothing.
#
#   plan-import.sh retro-label [--dry-run]
#       → add kind:bug to every existing bug that carries neither kind:plan nor
#         kind:bug. Idempotent (a bug already carrying a kind: label is skipped).
#         --dry-run prints the bugs that WOULD be labelled and a count.
#
#   plan-import.sh round-trip [--file <plans/x.md>]
#       → for each imported plan (matched by slug), regenerate the projection with
#         plan-project.sh and semantically diff it against the original plans/*.md:
#         title, the set of phase numbers, and each phase's derived state must
#         match. Prints one PLAN <slug>: OK / MISMATCH line per plan and a summary;
#         exits non-zero if any plan mismatches (the Phase 5 cutover gate).
#
# Exit: 0 on success; 1 on bad arguments, a failed git-bug step, or a round-trip
#       mismatch.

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

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
declare -rx LABELS="$DIR/plan-labels.sh"
declare -rx PROJECT="$DIR/plan-project.sh"
declare -rx ISSUE_CREATE="$DIR/../skills/issue-create/scripts/issue-create.sh"

die() {
    echo "Error: $1" >&2
    exit 1
}

# Every DIRECT git-bug access this script makes runs under the shared store lock.
# shellcheck disable=SC1091
source "${HARNESS_LIB_GITBUG_STORE_LOCK:=$(harness exec --path lib/gitbug-store-lock.sh)}"
export HARNESS_LIB_GITBUG_STORE_LOCK
# shellcheck source-path=SCRIPTDIR source=lib/plan-import-parse-lib.sh
source "$DIR/lib/plan-import-parse-lib.sh"
# shellcheck source-path=SCRIPTDIR source=lib/plan-import-import-lib.sh
source "$DIR/lib/plan-import-import-lib.sh"
# shellcheck source-path=SCRIPTDIR source=lib/plan-import-cmd-lib.sh
source "$DIR/lib/plan-import-cmd-lib.sh"

main() {
    local sub="${1:-}"
    shift || true
    case "$sub" in
        import) cmd_import "$@" ;;
        retro-label) cmd_retro_label "$@" ;;
        round-trip) cmd_round_trip "$@" ;;
        "" | -h | --help)
            sed -n '2,60p' "$0" | sed 's/^# \{0,1\}//'
            exit 1
            ;;
        *)
            die "unknown subcommand '$sub' (expected: import|retro-label|round-trip)"
            ;;
    esac
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
