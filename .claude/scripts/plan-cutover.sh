#!/usr/bin/env bash
# when: the git-bug plan store is empty/stale and you must IGNITE it — import every plans/*.md
#   into plan-bugs and prove the round-trip so resolvers return SOURCE=gitbug; the single
#   command the land path runs and a developer runs by hand to populate the store.
# usage: plan-cutover.sh [--dry-run] | chunked [--timeout <secs>|--status] | migrate | verify
# portability: any
# approved: yes
# plan-cutover.sh — the store-IGNITION step for the plan-tracking CRDT DAG
# (Plan 2026-07-29-plan-dag-hardening-self-triage, Phase 2, Decision D2).
#
# The 0.3.9 plan built the full import spine (plan-import.sh) but never ran it, so
# the git-bug store holds ZERO kind:plan bugs and every resolver falls through to
# SOURCE=file. This script IGNITES the store: it runs the idempotent `import` +
# `retro-label`, then runs plan-import.sh's round-trip report as the cutover GATE
# — the store may be trusted (SOURCE=gitbug) only if every imported plan's
# projection faithfully matches its file. It is the single command the land path
# (gh-pr-merge) invokes to populate the store at land, and the command a developer
# runs by hand to ignite the store in a worktree now (this plan's own dog-food).
#
# WHY THE ROUND-TRIP GATE RUNS AFTER IMPORT (D2 / D9): round-trip is a POST-import
# check — it reports MISMATCH for any plan NOT YET imported, so it cannot gate the
# first ignition (an empty store would fail it for every plan). Its role, per the
# plan-archive cutover gate (grammar §D9), is to assert that each IMPORTED plan's
# projection matches its file; that assertion is only meaningful once the import
# has run. So the order is import → retro-label → round-trip: ignite, then prove
# the ignition faithful. Import is additive and reversible (files stay in place;
# SOURCE=file fallback preserved), so even a post-import gate failure is a safe,
# documented rollback surface — the tooling keeps working on the file path.
#
# IDEMPOTENT (D2): plan-import.sh `import` is idempotent per slug and `retro-label`
# is idempotent per bug, so a second cutover run is a no-op — no duplicate plan-bug,
# no second kind:bug. Safe to run at every land and by hand any number of times.
#
# LOCKING (D1): this script makes at most ONE direct git-bug read of its own — the
# post-run kind:plan count in `verify` — and that read runs under with_store_lock.
# The `import` / `retro-label` / `round-trip` sub-invocations are NOT wrapped here:
# each already serializes its own git-bug access on the SAME shared store lock
# (plan-import.sh Phase-1 wiring), and re-acquiring that flock from a child while a
# parent held it would self-deadlock (flock is not reentrant across separate opens
# of the lock fd — see plan-import.sh's header). Serialization is therefore
# complete WITHOUT a parent-held lock spanning the children.
#
# THE DEADLOCK WORKAROUND (Plan 2026-07-29-verified-git-bug-store-migration, Phase
# 3, D3): a SINGLE-PROCESS multi-plan `import` wedges after the first plan on the
# git-bug 0.10.1 (bleve) internal deadlock — a wedge the shared store lock cannot
# prevent because it is internal to one git-bug process, not cross-process
# contention. 0.10.1 is the latest release, so there is no upstream fix. The
# `chunked` subcommand engineers around it: it imports ONE plan per FRESH git-bug
# process (one `plan-import.sh import --file <one>` invocation each), bounds each
# import with a PER-PLAN TIMEOUT, and is RESUMABLE — a re-run skips any plan already
# carrying a kind:plan bug (idempotent upsert-by-slug). On the first import that
# fails or times out, it STOPS and NAMES the wedged plan (feeding aa5d54f) rather
# than aborting silently, so the operator retries from exactly where it stopped.
#
# Usage
# -----
#   plan-cutover.sh [--dry-run]
#       Run the idempotent import + retro-label, then the round-trip gate.
#       --dry-run prints what import/retro-label WOULD do (delegating to their own
#       --dry-run), writing nothing and running no gate (nothing to verify).
#
#   plan-cutover.sh chunked [--timeout <secs>]
#       The deadlock workaround: import every plans/*.md ONE plan per FRESH git-bug
#       process, each bounded by a per-plan timeout (default $CUTOVER_PLAN_TIMEOUT,
#       overridable by env or --timeout). Already-imported plans (a kind:plan bug
#       already carries their slug) are SKIPPED, so the loop is resumable — a re-run
#       continues from any wedge. On the FIRST import failure/timeout it STOPS and
#       names the wedged plan (exit non-zero); it does not continue to the next plan.
#       After every plan is imported it runs retro-label + the round-trip gate.
#
#   plan-cutover.sh migrate [--timeout <secs>]
#       The GATED LIVE-MIGRATION entry point (Plan 2026-07-29-verified-git-bug-store-
#       migration, Phase 5, D2). Runs the Phase 4 PER-PLAN VERIFIED loop
#       (plan-migrate.sh) — import one plan per fresh git-bug process, then
#       three-way-VERIFY it (plan-resolve.sh SOURCE=gitbug + a kind:plan bug for the
#       slug + a byte-stable projection) before advancing; fail-fast + resumable —
#       and then runs plan-import.sh's round-trip report as the store-wide acceptance
#       GATE. This is the ONE entry point reachable both for the in-plan dogfood run
#       (D2, the deliverable) and as the idempotent land-time backstop
#       (plan-tag-on-merge.sh). It REPLACES the earlier read-only round-trip-only
#       wiring (591b43b): the round-trip alone never imported anything; this actually
#       moves the plans into the store and then gates on the round-trip.
#
#   plan-cutover.sh verify
#       Report the post-ignition state without mutating: the kind:plan bug count
#       (read under with_store_lock) and, given --plan <label>, whether that label
#       resolves SOURCE=gitbug. Exit non-zero if the store holds no kind:plan bug.
#
# Exit: 0 on success; non-zero on a round-trip MISMATCH (gate failure), a failed
#       import/retro-label step, a chunked/migrate per-plan timeout/failure (naming
#       the wedged plan), or (verify) an un-ignited store.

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
declare -rx IMPORT="$DIR/plan-import.sh"
declare -rx RESOLVE="$DIR/plan-resolve.sh"
declare -rx MIGRATE="$DIR/plan-migrate.sh"

# Per-plan import timeout (seconds) for the chunked workaround. Overridable by env
# or --timeout so a bats fixture can drive a fast, deterministic timeout. `:=` only
# assigns when unset, so a caller/test that pre-set it is respected.
: "${CUTOVER_PLAN_TIMEOUT:=120}"

# shellcheck disable=SC1091
source "${HARNESS_LIB_GITBUG_STORE_LOCK:=$(harness exec --path lib/gitbug-store-lock.sh)}"
export HARNESS_LIB_GITBUG_STORE_LOCK
# shellcheck source-path=SCRIPTDIR source=plan-labels.sh
# shellcheck disable=SC1091
source "$DIR/plan-labels.sh"
# shellcheck source-path=SCRIPTDIR source=lib/plan-cutover-lib.sh
source "$DIR/lib/plan-cutover-lib.sh"

main() {
    local sub="${1:-}"
    case "$sub" in
        verify)
            shift
            cmd_verify "$@"
            ;;
        chunked)
            shift
            cmd_chunked "$@"
            ;;
        migrate)
            shift
            cmd_migrate "$@"
            ;;
        --dry-run | "")
            cmd_cutover "$@"
            ;;
        -h | --help)
            sed -n '2,60p' "$0" | sed 's/^# \{0,1\}//'
            exit 1
            ;;
        *)
            die "unknown subcommand '$sub' (expected: [--dry-run] | chunked | migrate | verify)"
            ;;
    esac
}

# Run only when executed directly; a `source` (bats) leaves the functions callable
# for direct unit testing (mirrors plan-import.sh).
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
