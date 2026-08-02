#!/opt/homebrew/bin/bash
# when: a plan-tracking consumer must list kind:plan or kind:bug bugs reliably (git-bug 0.10.1
#   bleve `git bug ls` is incomplete) via refs/bugs/* + locked show, rather than re-implementing
#   the ref scan and kind filter.
# usage: plan-bug-enumerate.sh [--kind plan|bug] [--label <k>] [--strict]
# approved: yes
# plan-bug-enumerate.sh — the RELIABLE, kind-scoped enumeration of the git-bug
# store (Plan 2026-07-30-plan-tracking-store-health-and-shell-safety-hardening,
# Phase 2; bug aaf8251, Decision Log D3/D6).
#
# `git bug ls` (bleve index) is the only fast list view, but on git-bug 0.10.1 it
# is stale/incomplete here — it surfaces only 3 of 135 bugs and `--format json`
# fails on ~19 — while per-ref `git bug bug show` and a direct `refs/bugs/*` scan
# work fine (bug aaf8251). This script IS the fallback the index cannot provide:
# it lists every bug id straight from `refs/bugs/*` and reads each under the store
# lock, so the plan-tracking scripts get a complete, deterministic enumeration
# regardless of index state.
#
# Delineation contract (D6). Plans and real bugs share one `refs/bugs/*` namespace,
# distinguished only by the `kind:plan` / `kind:bug` discriminator label. This
# script makes the two DISJOINT views the invariant: `--kind plan` emits only
# kind:plan bugs and `--kind bug` only kind:bug bugs, so a bug listing can NEVER
# show a plan (and vice versa). A bug carrying neither discriminator, or both, is a
# delineation violation: under `--strict` it is emitted to a warning channel
# (stderr, `DELINEATION-VIOLATION=<id> (<why>)`) so kindless/dual-kind bugs are
# surfaced, not silently mis-filed.
#
# Every store read serializes on the shared store lock (with_store_lock), honoring
# the PR #75 rule: validate first, take the lock for the pre-planned read, release —
# never bracket a slow scan under the lock. The `refs/bugs/*` scan itself is a plain
# git ref read (not a git-bug store read), so it runs OUTSIDE the lock; only the
# per-bug `git bug bug show` reads take it.
#
# Usage
# -----
#   plan-bug-enumerate.sh [--kind plan|bug] [--label <k>] [--strict]
#       → emit a stable TSV, one row per matching bug, columns:
#           <id>\t<status>\t<labels-csv>\t<title>
#         sorted by id (deterministic). No header row (machine-readable).
#         --kind plan|bug  restrict to that discriminator (the delineation view).
#         --label <k>      further restrict to bugs carrying the exact label <k>.
#         --strict         emit `DELINEATION-VIOLATION=<id> (<why>)` to stderr for
#                          any bug carrying neither or both discriminators, and
#                          exit 2 if any violation was seen (rows still print).
#
# Exit: 0 on success; 1 on bad arguments or git-bug absence; 2 under --strict when
# a delineation violation was found.

set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

die() {
    echo "Error: $1" >&2
    exit 1
}

# Sourced AFTER die so the helper keeps this script's own die. Provides
# with_store_lock for the per-bug reads.
# shellcheck source-path=SCRIPTDIR source=lib/gitbug-store-lock.sh
# shellcheck disable=SC1091  # sourced helper is followed under -x; plain gate cannot open it
source "$DIR/lib/gitbug-store-lock.sh"

# gitbug_available — true iff a git-bug the scripts can drive is present. The store
# cannot be enumerated without it; absence is a hard error (unlike plan-resolve.sh,
# which treats absence as a fall-back-to-file signal — enumeration has no fallback).
gitbug_available() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# _read_bug_json <id> — the bug's `git bug bug show --format json`, or empty on a
# read failure. Direct git-bug read; only ever called through with_store_lock (D1).
_read_bug_json() {
    git bug bug show "$1" --format json 2>/dev/null || true
}

# all_bug_ids — every bug id, one per line, from a DIRECT `refs/bugs/*` scan (the
# reliable path the stale bleve index cannot provide). This is a plain git ref read,
# not a git-bug store read, so it needs no store lock.
all_bug_ids() {
    local ref id
    while IFS= read -r ref; do
        id="${ref#refs/bugs/}"
        [[ -n "$id" ]] && printf '%s\n' "$id"
    done < <(git for-each-ref --format='%(refname)' 'refs/bugs/*')
}

cmd_enumerate() {
    local kind="" label="" strict=false
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --kind) kind="${2:-}" && shift 2 ;;
            --label) label="${2:-}" && shift 2 ;;
            --strict) strict=true && shift ;;
            *) die "enumerate: unknown argument '$1'" ;;
        esac
    done
    case "$kind" in
        "" | plan | bug) ;;
        *) die "enumerate: --kind must be 'plan' or 'bug' (got '$kind')" ;;
    esac
    gitbug_available || die "git-bug not available — cannot enumerate the store"

    # Collect ids first (validate/enumerate the ref list before any per-bug read).
    # Drain into an array with while-read (never mapfile) and guard the empty case.
    local ids=() line
    while IFS= read -r line; do
        [[ -n "$line" ]] || continue
        ids+=("$line")
    done < <(all_bug_ids)
    ((${#ids[@]} > 0)) || return 0

    local rows=() id json is_plan is_bug status title labels
    local violations=0
    for id in "${ids[@]}"; do
        json="$(with_store_lock _read_bug_json "$id")"
        [[ -n "$json" ]] || continue
        is_plan="$(printf '%s' "$json" | jq -r '[.labels[]? | select(. == "kind:plan")] | length')"
        is_bug="$(printf '%s' "$json" | jq -r '[.labels[]? | select(. == "kind:bug")] | length')"

        # Delineation check (D6): a bug must carry exactly one discriminator. Kindless
        # or dual-kind bugs are surfaced under --strict, never silently mis-filed.
        if [[ "$strict" == true ]]; then
            if [[ "$is_plan" -eq 0 && "$is_bug" -eq 0 ]]; then
                echo "DELINEATION-VIOLATION=${id} (no kind: discriminator)" >&2
                violations=$((violations + 1))
            elif [[ "$is_plan" -gt 0 && "$is_bug" -gt 0 ]]; then
                echo "DELINEATION-VIOLATION=${id} (both kind:plan and kind:bug)" >&2
                violations=$((violations + 1))
            fi
        fi

        # Kind filter: the disjoint-view contract. A bug view excludes every kind:plan
        # bug and vice versa; a bug missing the requested discriminator is skipped.
        case "$kind" in
            plan) [[ "$is_plan" -gt 0 ]] || continue ;;
            bug) [[ "$is_bug" -gt 0 ]] || continue ;;
        esac

        # Optional exact-label filter (e.g. --label landed:0.3.14, --label priority:high).
        if [[ -n "$label" ]]; then
            local has_label
            has_label="$(printf '%s' "$json" | jq -r --arg l "$label" '[.labels[]? | select(. == $l)] | length')"
            [[ "$has_label" -gt 0 ]] || continue
        fi

        status="$(printf '%s' "$json" | jq -r '.status')"
        title="$(printf '%s' "$json" | jq -r '.title')"
        # Labels as a comma-separated field (tabs/newlines are not label-legal, so a
        # comma join is unambiguous within the tab-delimited row).
        labels="$(printf '%s' "$json" | jq -r '[.labels[]?] | join(",")')"
        rows+=("${id}"$'\t'"${status}"$'\t'"${labels}"$'\t'"${title}")
    done

    # Sort by id (column 1) for a deterministic, byte-stable listing.
    if ((${#rows[@]} > 0)); then
        printf '%s\n' "${rows[@]}" | LC_ALL=C sort -t$'\t' -k1,1
    fi

    [[ "$strict" == true && "$violations" -gt 0 ]] && return 2
    return 0
}

main() {
    case "${1:-}" in
        -h | --help)
            sed -n '2,50p' "$0" | sed 's/^# \{0,1\}//'
            exit 1
            ;;
        *) cmd_enumerate "$@" ;;
    esac
}

# Run only when executed directly; a `source` (bats) leaves the functions callable.
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
