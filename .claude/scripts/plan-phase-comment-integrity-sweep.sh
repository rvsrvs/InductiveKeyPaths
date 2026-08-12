#!/opt/homebrew/bin/bash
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

set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

die() {
    echo "Error: $1" >&2
    exit 1
}

# with_store_lock only (NOT plan-project.sh: it and plan-import.sh both
# `readonly`-declare LABELS to the same path, and sourcing both in one process
# crashes under set -e on the second declaration).
# shellcheck source-path=SCRIPTDIR source=lib/gitbug-store-lock.sh
# shellcheck disable=SC1091
source "$DIR/lib/gitbug-store-lock.sh"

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

main() {
    local status="all" repair=false dry_run=false
    local -A excluded_slugs=()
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

    local repo
    repo="$(git rev-parse --show-toplevel)" || die "not inside a git worktree"

    # Enumeration only (id + status) — cheap, reliable (plan-bug-enumerate.sh
    # bypasses the stale bleve `git bug ls` index). Comment BODIES are fetched
    # per-bug below via plan_json, since the bulk snapshot can't provide them.
    local ids_tsv
    ids_tsv="$(/opt/homebrew/bin/bash "$ENUMERATE_SCRIPT" --kind plan --status "$status")" ||
        die "cannot enumerate kind:plan bugs"
    [[ -n "$ids_tsv" ]] || {
        echo "# plan-phase-comment-integrity-sweep: no kind:plan bugs found"
        return 0
    }

    local re='\A<!-- node: ([a-z0-9-]+) --><!-- deps: [^>]*-->[ \t\r\n]*\z'
    local rows=""
    local id _bug_st _labels _title bug_json bug_rows
    while IFS=$'\t' read -r id _bug_st _labels _title; do
        [[ -n "$id" ]] || continue
        bug_json="$(plan_bug_json "$id")" || continue
        # One jq pass per bug: test every non-create comment against the exact
        # stub-header regex, emit a row for each match. \A/\z (not ^/$) so a
        # match can only span the WHOLE message — Oniguruma's ^/$ default to
        # per-line, which would misflag a multi-line rich comment whose first
        # line happens to be the header.
        bug_rows="$(printf '%s' "$bug_json" | jq -r --arg re "$re" '
            {
                id: .id,
                status: .status,
                slug: ([.labels[]? | select(startswith("slug:")) | sub("^slug:"; "")] | .[0] // ""),
                msgs: [.comments[1:][]?.message // ""]
            }
            | .id as $id | .status as $st | .slug as $slug
            | .msgs[]
            | select(test($re))
            | [$id, $st, $slug, match($re).captures[0].string] | @tsv
        ' 2>/dev/null || true)"
        [[ -n "$bug_rows" ]] && rows="${rows}${bug_rows}"$'\n'
    done <<<"$ids_tsv"

    rows="${rows%$'\n'}"
    [[ -n "$rows" ]] || {
        echo "# plan-phase-comment-integrity-sweep: no stub phase comments found"
        return 0
    }

    local -A repaired_slugs=()
    local found=0 unrepaired=0
    local id st slug node file phase_n verdict
    while IFS=$'\t' read -r id st slug node; do
        [[ -n "$id" ]] || continue
        found=$((found + 1))
        file="$repo/plans/$slug.md"
        verdict="NEEDS-MANUAL-REVIEW"
        if [[ -f "$file" ]]; then
            phase_n="$(node_to_phase_number "$file" "$node" || true)"
            if [[ -n "$phase_n" ]] && phase_block_has_content "$file" "$phase_n"; then
                verdict="REPAIRABLE"
            fi
        fi
        printf '%s\t%s\t%s\t%s\t%s\n' "$id" "$st" "$slug" "$node" "$verdict"

        # fixed_now: this row's stub is actually being cleared THIS run — only
        # true for a REPAIRABLE verdict with --repair, no --dry-run, and the
        # slug not on the --exclude-slug list. Detection mode (no --repair),
        # --dry-run, and an excluded slug never clear anything, so a found stub
        # still counts as unrepaired even when it's classified REPAIRABLE — that
        # classification is a diagnosis, not a fix.
        local fixed_now=false
        if [[ -n "${excluded_slugs[$slug]:-}" ]]; then
            if [[ "$verdict" == "REPAIRABLE" && "$repair" == true && -z "${repaired_slugs[$slug]:-}" ]]; then
                repaired_slugs[$slug]=1
                printf '# SKIPPING slug=%s (excluded)\n' "$slug" >&2
            fi
        elif [[ "$verdict" == "REPAIRABLE" && "$repair" == true ]]; then
            if [[ "$dry_run" == true ]]; then
                if [[ -z "${repaired_slugs[$slug]:-}" ]]; then
                    repaired_slugs[$slug]=1
                    printf '# WOULD-REPAIR slug=%s via: %s --file %s\n' "$slug" "$REIMPORT" "$file" >&2
                fi
            else
                if [[ -z "${repaired_slugs[$slug]:-}" ]]; then
                    repaired_slugs[$slug]=1
                    printf '# REPAIRING slug=%s via plan-reimport.sh\n' "$slug" >&2
                    /opt/homebrew/bin/bash "$REIMPORT" --file "$file" >&2 ||
                        die "repair: plan-reimport.sh failed for '$file'"
                fi
                fixed_now=true
            fi
        fi
        [[ "$fixed_now" == true ]] || unrepaired=$((unrepaired + 1))
    done <<<"$rows"

    printf '# %d stub phase comment(s) found; %d need manual review\n' "$found" "$unrepaired" >&2
    [[ "$unrepaired" -eq 0 ]]
}

main "$@"
