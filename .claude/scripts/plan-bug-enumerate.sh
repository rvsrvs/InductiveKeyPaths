#!/usr/bin/env bash
# when: you need a complete, kind-scoped list of git-bug store entries — use instead of
#   `git bug ls` which has a stale bleve index on git-bug 0.10.1.
# usage: plan-bug-enumerate.sh [--kind plan|bug] [--status open|closed|all] [--label <k>] [--strict]
# portability: any
# approved: yes
# plan-bug-enumerate.sh — the RELIABLE, kind-scoped enumeration of the git-bug
# store (Plan 2026-07-30-plan-tracking-store-health-and-shell-safety-hardening,
# Phase 2; bug aaf8251, Decision Log D3/D6).
#
# `git bug ls` (bleve index) is the only fast list view, but on git-bug 0.10.1 it
# is stale/incomplete here — it surfaces only 3 of 135 bugs and `--format json`
# fails on ~19 — while per-ref `git bug bug show` and a direct `refs/bugs/*` scan
# work fine (bug aaf8251). This script IS the fallback the index cannot provide.
#
# Fast path (default). Reads git objects directly — no git-bug process per entry.
# Algorithm: git for-each-ref → level-by-level chain walk with two batch-check calls
# per level → one git cat-file --batch for all blob content → jq --slurp reconstruction.
# Approximately 10× faster than the git-bug-per-bug loop on a store with deep chains.
# LC_ALL=C guards the read -N byte count against multi-byte UTF-8 desync in blob content.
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
# Usage
# -----
#   plan-bug-enumerate.sh [--kind plan|bug] [--status open|closed|all] [--label <k>] [--strict]
#       → emit a stable TSV, one row per matching bug, columns:
#           <id>\t<status>\t<labels-csv>\t<title>
#         sorted by id (deterministic). No header row (machine-readable).
#         --kind plan|bug           restrict to that discriminator (default: all).
#         --status open|closed|all  filter by status (default: open).
#         --label <k>               restrict to bugs carrying the exact label <k>.
#         --strict                  emit `DELINEATION-VIOLATION=<id> (<why>)` to stderr
#                                   for any bug with neither or both discriminators,
#                                   and exit 2 if any violation was seen (rows still print).
#
# Exit: 0 on success; 1 on bad arguments; 2 under --strict when a violation was found.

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

die() {
    echo "Error: $1" >&2
    exit 1
}

# shellcheck source-path=SCRIPTDIR source=lib/plan-bug-enumerate-lib.sh
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/plan-bug-enumerate-lib.sh"


cmd_enumerate() {
    local kind="" label="" strict=false status_filter="open"
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --kind) kind="${2:-}" && shift 2 ;;
            --status) status_filter="${2:-}" && shift 2 ;;
            --label) label="${2:-}" && shift 2 ;;
            --strict) strict=true && shift ;;
            *) die "enumerate: unknown argument '$1'" ;;
        esac
    done
    case "$kind" in
        "" | plan | bug) ;;
        *) die "enumerate: --kind must be 'plan' or 'bug' (got '$kind')" ;;
    esac
    case "$status_filter" in
        open | closed | all) ;;
        *) die "enumerate: --status must be 'open', 'closed', or 'all' (got '$status_filter')" ;;
    esac

    _enumerate_fast "$kind" "$status_filter" "$label" "$strict"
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
