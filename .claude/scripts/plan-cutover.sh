#!/opt/homebrew/bin/bash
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
# Usage
# -----
#   plan-cutover.sh [--dry-run]
#       Run the idempotent import + retro-label, then the round-trip gate.
#       --dry-run prints what import/retro-label WOULD do (delegating to their own
#       --dry-run), writing nothing and running no gate (nothing to verify).
#
#   plan-cutover.sh verify
#       Report the post-ignition state without mutating: the kind:plan bug count
#       (read under with_store_lock) and, given --plan <label>, whether that label
#       resolves SOURCE=gitbug. Exit non-zero if the store holds no kind:plan bug.
#
# Exit: 0 on success; non-zero on a round-trip MISMATCH (gate failure), a failed
#       import/retro-label step, or (verify) an un-ignited store.

set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly IMPORT="$DIR/plan-import.sh"
readonly RESOLVE="$DIR/plan-resolve.sh"

die() {
    echo "Error: $1" >&2
    exit 1
}

# Sourced AFTER die so the helper keeps this script's own die. Provides
# with_store_lock for the single direct git-bug read in `verify`.
# shellcheck source-path=SCRIPTDIR source=lib/gitbug-store-lock.sh
# shellcheck disable=SC1091  # sourced helper is followed under -x; plain gate cannot open it
source "$DIR/lib/gitbug-store-lock.sh"

# gitbug_available — true iff a git-bug the scripts can drive is present. The
# cutover cannot ignite a store it cannot reach; a host with no git-bug is a hard
# error here (unlike plan-resolve.sh, where absence just means SOURCE=file).
gitbug_available() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# _read_kind_plan_count — the number of kind:plan bugs in the store. Direct git-bug
# read; only ever called through with_store_lock (D1).
_read_kind_plan_count() {
    git bug bug --format json 2>/dev/null |
        jq '[.[] | select(any(.labels[]?; . == "kind:plan"))] | length' 2>/dev/null || echo 0
}

# --- cutover (the ignition) -------------------------------------------------

cmd_cutover() {
    local dry=false
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --dry-run) dry=true && shift ;;
            *) die "cutover: unknown argument '$1'" ;;
        esac
    done
    gitbug_available || die "git-bug not available — cannot ignite the store"

    if [[ "$dry" == true ]]; then
        # A dry run mutates nothing, so there is no post-import projection to gate;
        # just show what import/retro-label WOULD do.
        echo "# cutover: import (dry-run)"
        bash "$IMPORT" import --dry-run
        echo "# cutover: retro-label (dry-run)"
        bash "$IMPORT" retro-label --dry-run
        echo "# cutover: dry-run only — store unchanged"
        return 0
    fi

    # IGNITE: idempotent import + retro-label. Both are no-ops on a re-run.
    echo "# cutover: import"
    bash "$IMPORT" import
    echo "# cutover: retro-label"
    bash "$IMPORT" retro-label

    # GATE (post-import, D2/D9): every imported plan's projection must match its
    # file. round-trip exits non-zero on any MISMATCH; the store stays populated
    # (import is additive) but must not be trusted until the drift is resolved —
    # the SOURCE=file fallback keeps the tooling working meanwhile (grammar §D9).
    echo "# cutover: round-trip gate"
    bash "$IMPORT" round-trip ||
        die "round-trip gate FAILED after import — a projection drifted from its file; store populated but NOT to be trusted until resolved (SOURCE=file fallback stays live)"
    echo "# cutover: store ignited and round-trip clean"
}

# --- verify (no mutation) ---------------------------------------------------

cmd_verify() {
    local plan=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --plan) plan="${2:-}" && shift 2 ;;
            *) die "verify: unknown argument '$1'" ;;
        esac
    done
    gitbug_available || die "git-bug not available — cannot verify the store"

    local count
    count="$(with_store_lock _read_kind_plan_count)"
    echo "KIND_PLAN_COUNT=${count}"

    if [[ -n "$plan" ]]; then
        local src
        src="$(bash "$RESOLVE" "$plan" | sed -n 's/^SOURCE=//p')"
        echo "PLAN=${plan}"
        echo "SOURCE=${src}"
        [[ "$src" == "gitbug" ]] ||
            die "verify: '$plan' resolves SOURCE=$src (expected gitbug after ignition)"
    fi

    [[ "$count" -gt 0 ]] || die "verify: store holds no kind:plan bug (not ignited)"
    echo "# verify: store ignited (${count} kind:plan bug(s))"
}

main() {
    local sub="${1:-}"
    case "$sub" in
        verify)
            shift
            cmd_verify "$@"
            ;;
        --dry-run | "")
            cmd_cutover "$@"
            ;;
        -h | --help)
            sed -n '2,50p' "$0" | sed 's/^# \{0,1\}//'
            exit 1
            ;;
        *)
            die "unknown subcommand '$sub' (expected: [--dry-run] | verify)"
            ;;
    esac
}

# Run only when executed directly; a `source` (bats) leaves the functions callable
# for direct unit testing (mirrors plan-import.sh).
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
