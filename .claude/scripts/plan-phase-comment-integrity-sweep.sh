#!/usr/bin/env bash
# when: auditing the git-bug store for plan phase-comments that never got past the
#   bulk-import stub (header-only, no title/body) — the content-loss class behind
#   design-concern bug 7b49bcc, distinct from the ordering/clobber race in
#   plan-project.sh. Run before trusting any plan's projected phase content, and
#   before deploying a plan-project.sh staleness guard (which would otherwise
#   "bless" a stub as canonical).
# usage: plan-phase-comment-integrity-sweep.sh [--status open|closed|all] [--repair] [--dry-run]
#        [--exclude-slug <slug>]...
# portability: any
# approved: yes
# plan-phase-comment-integrity-sweep.sh — detect and (optionally) repair
# header-only phase comments left by plan-bug.sh's bulk import path.
#
# Root cause (bug 7b49bcc): `_cmd_import_body` in plan-bug.sh writes ONLY the
# write-once header (`plan-labels.sh header <node> <deps>` — a single
# `<!-- node: … --><!-- deps: … -->` line, ~37-44 bytes) as each phase's comment
# body at import time. It never includes the phase's title/markdown content,
# unlike `cmd_phase_add` (used for single-phase additions after initial import),
# which correctly concatenates header + phase_md. A plan that has never been
# through a `plan-reimport.sh` cycle since its bulk import (e.g. plan-review's
# apply-and-reimport step, or a manual reimport) still carries these stubs.
#
# Detection is exact, not heuristic: a stub comment's ENTIRE message matches the
# header line and nothing else (`\A<!-- node: … --><!-- deps: … -->[ \t\r\n]*\z`
# — anchored to the absolute start/end of the string, not per-line, so a
# multi-line rich comment whose first line happens to be a header is never
# misflagged).
#
# Usage
# -----
#   plan-phase-comment-integrity-sweep.sh [--status open|closed|all] [--repair] [--dry-run]
#       [--exclude-slug <slug>]...
#       --status        which kind:plan bugs to scan (default: all).
#       --repair        for each stub whose plans/<slug>.md still has real content for
#                        that phase, run `plan-reimport.sh --file plans/<slug>.md` (once
#                        per affected slug, not once per phase) to push it back into
#                        git-bug. Without --repair, this is detection-only.
#       --dry-run       with --repair, print what would be reimported without doing it.
#       --exclude-slug  (repeatable) a slug to exclude from repair — detection output
#                        still reports its true REPAIRABLE/NEEDS-MANUAL-REVIEW verdict,
#                        but --repair never runs plan-reimport.sh for it. Use this for a
#                        slug with unresolved duplicate plan-bugs, where plan-reimport.sh
#                        would resolve by slug over an ambiguous set and could target the
#                        wrong duplicate.
#
#   Output (detection): one TSV row per stub phase comment —
#     <bug-id>\t<status>\t<slug>\t<node>\t<verdict>
#   verdict is one of:
#     REPAIRABLE            — plans/<slug>.md exists and that phase's section has
#                              real content beyond the `## Phase N` heading.
#     NEEDS-MANUAL-REVIEW   — plans/<slug>.md is missing, or its phase section is
#                              ALSO just a bare heading (content lost on both
#                              sides — recoverable only from git history, if at all).
#
# Exit: 0 if no stub comments found (or --repair fixed every REPAIRABLE one and
# none were NEEDS-MANUAL-REVIEW); 1 if any stub remains unrepaired after running
# (detection mode always exits 1 when stubs are found, so it gates CI).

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

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIR="$SCRIPT_DIR"

die() {
    echo "Error: $1" >&2
    exit 1
}

# with_store_lock only (NOT plan-project.sh: it and plan-import.sh both
# `readonly`-declare LABELS to the same path, and sourcing both in one process
# crashes under set -e on the second declaration).
# shellcheck disable=SC1091
source "${HARNESS_LIB_GITBUG_STORE_LOCK:=$(harness exec --path lib/gitbug-store-lock.sh)}"
export HARNESS_LIB_GITBUG_STORE_LOCK

# Source plan-import.sh for phase_numbers/phase_node_slug/phase_block — its
# BASH_SOURCE guard means sourcing never runs its main().
# shellcheck source-path=SCRIPTDIR source=plan-import.sh
# shellcheck disable=SC1091
source "$DIR/plan-import.sh"

REIMPORT="$DIR/plan-reimport.sh"
ENUMERATE_SCRIPT="$DIR/plan-bug-enumerate.sh"

# plan_bug_json <id> — the single-bug JSON for a kind:plan bug, comment bodies
# included. The bulk snapshot format (gitbug_snapshot_all, used elsewhere for
# speed) stores `comments` as a bare integer count, not the message array —
# only `git bug bug show <id> --format json` carries full comment bodies
# (documented at plan-project.sh's plan_json). Returns empty and a non-zero
# status on any failure (missing bug, not kind:plan) rather than exiting the
# whole sweep, so one bad id doesn't abort the run.
plan_bug_json() {
    local id="$1" json
    json="$(with_store_lock git bug bug show "$id" --format json 2>/dev/null)" || return 1
    [[ -n "$json" ]] || return 1
    printf '%s' "$json" | jq -e 'any(.labels[]?; . == "kind:plan")' >/dev/null 2>&1 || return 1
    printf '%s' "$json"
}

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# phase_block_has_content <file> <n> — true iff phase N's section in <file> has
# any non-blank line after the `## Phase N …` heading itself.
phase_block_has_content() {
    local file="$1" n="$2" block body
    block="$(phase_block "$file" "$n")"
    body="$(printf '%s\n' "$block" | tail -n +2)"
    [[ -n "${body//[[:space:]]/}" ]]
}

# node_to_phase_number <file> <node> — the `## Phase N` number whose derived
# node slug matches <node>, or empty if none does.
node_to_phase_number() {
    local file="$1" node="$2" n
    while IFS= read -r n; do
        [[ -n "$n" ]] || continue
        if [[ "$(phase_node_slug "$n")" == "$node" ]]; then
            printf '%s' "$n"
            return 0
        fi
    done < <(phase_numbers "$file")
    return 1
}

# shellcheck source-path=SCRIPTDIR source=lib/plan-phase-comment-integrity-sweep-lib.sh
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/plan-phase-comment-integrity-sweep-lib.sh"

main() {
    local status="all"
    repair=false
    dry_run=false
    declare -gA excluded_slugs=()
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --status) status="${2:-}" && shift 2 ;;
            --repair) repair=true && shift ;;
            --dry-run) dry_run=true && shift ;;
            --exclude-slug)
                [[ -n "${2:-}" ]] || die "--exclude-slug requires a slug argument"
                excluded_slugs["$2"]=1 && shift 2
                ;;
            *) die "unknown argument '$1'" ;;
        esac
    done
    [[ "$status" =~ ^(open|closed|all)$ ]] || die "--status must be open|closed|all"

    gitbug_available || die "git-bug not available — cannot sweep the store"
    integrity_run "$status"
}

main "$@"
