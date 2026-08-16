#!/usr/bin/env bash
# when: you must migrate the plan store with a per-plan ACCEPTANCE gate — import one plan at a
#   time and verify it resolves SOURCE=gitbug with a byte-stable projection before advancing —
#   rather than the bulk chunked import (plan-cutover.sh chunked), which only checks presence.
# usage: plan-migrate.sh [--timeout <secs>] | --status
# portability: any
# approved: yes
# plan-migrate.sh — the PER-PLAN VERIFIED migration loop
# (Plan 2026-07-29-verified-git-bug-store-migration-and-mechanical-land, Phase 4,
# Decision D1).
#
# Phase 3 gave `plan-cutover.sh chunked` a chunk-one-plan-per-fresh-process import
# with a per-plan timeout and a resumable skip-done loop. That loop imports and
# checks only that a plan is IMPORTED (a kind:plan bug carries its slug). This
# script adds the missing acceptance gate: after importing one plan it VERIFIES
# that plan THREE ways before advancing to the next —
#
#   1. plan-resolve.sh <slug> returns SOURCE=gitbug with a non-empty PLAN_BUG_ID;
#   2. the locked store JSON holds a kind:plan bug carrying slug:<slug>;
#   3. the plan's projection is byte-stable — `plan-project.sh plan <slug> --stdout`
#      is byte-identical to the on-disk plans/<slug>.md.
#
# Only when all three hold does the loop advance. On the FIRST import-or-verify
# failure it STOPS and reports exactly which plan wedged and why (D1 fail-fast). A
# plan that already verifies SOURCE=gitbug is SKIPped, so a re-run continues from
# the wedge (D1 resumable). The plan is done only when every plans/*.md verifies
# SOURCE=gitbug — "all plans SOURCE=gitbug" is the hard acceptance bar.
#
# WHY A SEPARATE SCRIPT FROM `chunked` (Phase 3): `chunked`'s resume check is a
# cheap "is a kind:plan bug present for this slug" read; this loop's advance gate is
# the full three-way verify (resolve + JSON + byte-stable projection). Keeping the
# verified loop here leaves `chunked` as the pure import mechanism it is and gives
# the verified migration its own route-tested decision function.
#
# LOCKING (D5): every DIRECT store read this script makes (the resume check and the
# JSON verify) runs under with_store_lock. The delegated subprocesses —
# plan-import.sh (via import_one), plan-resolve.sh, plan-project.sh — each acquire
# the SAME shared flock THEMSELVES, so they are NOT re-wrapped here: re-acquiring
# that flock from a child while this parent held it would self-deadlock (flock is
# not reentrant across separate opens; see plan-import.sh's header). Serialization
# is therefore complete without a parent-held lock spanning the children.
#
# Usage
# -----
#   plan-migrate.sh [--timeout <secs>]
#       Run the verified loop over every plans/*.md (excluding INDEX.md). For each
#       plan in sorted order: SKIP if it already verifies SOURCE=gitbug; else import
#       it (one plan, fresh process, bounded by the per-plan timeout — Phase 3's
#       import_one), then verify it three ways. Advance on a full verify; STOP and
#       name the plan on the first import-or-verify failure. Idempotent + resumable:
#       a re-run skips already-verified plans. Exit 0 iff every plan verifies.
#
#   plan-migrate.sh --status
#       Report progress without mutating: total plan files, how many verify
#       SOURCE=gitbug, and the list of not-yet-verified plans. Exit 0 iff every
#       plan verifies (the hard bar); non-zero while any plan is still SOURCE=file.
#
# Exit: 0 when every plan verifies SOURCE=gitbug; non-zero on the first per-plan
#       import/verify failure (naming the wedged plan) or (--status) an incomplete
#       migration.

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
readonly IMPORT="$DIR/plan-import.sh"
readonly RESOLVE="$DIR/plan-resolve.sh"
readonly PROJECT="$DIR/plan-project.sh"

# Per-plan import timeout (seconds), reusing Phase 3's env contract so one setting
# governs both loops. `:=` only assigns when unset, so a caller/test that pre-set it
# is respected.
: "${CUTOVER_PLAN_TIMEOUT:=120}"

die() {
    echo "Error: $1" >&2
    exit 1
}

# Sourced AFTER die so the helper keeps this script's own die. Provides
# with_store_lock for the two direct git-bug reads (resume check + JSON verify).
# shellcheck disable=SC1091  # sourced helper is followed under -x; plain gate cannot open it
source "${HARNESS_LIB_GITBUG_STORE_LOCK:=$(harness exec --path lib/gitbug-store-lock.sh)}"
export HARNESS_LIB_GITBUG_STORE_LOCK

# Single-source DATE_SLUG_RE for is_schedulable_label (Plan
# 2026-07-30-land-path-hardening Phase 6 / 2b206ff). Sourced for the grammar
# readonlys only — plan-labels.sh's CLI main is gated and does not run.
# shellcheck source-path=SCRIPTDIR source=plan-labels.sh
# shellcheck disable=SC1091
source "$DIR/plan-labels.sh"

# shellcheck source-path=SCRIPTDIR source=lib/plan-migrate-lib.sh
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/plan-migrate-lib.sh"
# shellcheck source-path=SCRIPTDIR source=lib/plan-migrate-cmd-lib.sh
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/plan-migrate-cmd-lib.sh"

main() {
    local sub="${1:-}"
    case "$sub" in
        --status)
            shift
            cmd_status "$@"
            ;;
        --timeout | "")
            cmd_migrate "$@"
            ;;
        -h | --help)
            sed -n '2,60p' "$0" | sed 's/^# \{0,1\}//'
            exit 1
            ;;
        *)
            die "unknown subcommand '$sub' (expected: [--timeout <secs>] | --status)"
            ;;
    esac
}

# Run only when executed directly; a `source` (bats) leaves the functions callable
# for direct unit testing (mirrors plan-cutover.sh / plan-import.sh).
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
