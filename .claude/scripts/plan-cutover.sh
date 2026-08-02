#!/opt/homebrew/bin/bash
# when: the git-bug plan store is empty/corrupt and you must EMERGENCY-REPAIR it — import
#   every plans/*.md into plan-bugs and prove the round-trip. Not the land happy path:
#   land prefers single-plan import + plan-assert-gitbug (hard-gate plan D4); invoke full
#   migrate only when that assert fails.
# usage: plan-cutover.sh [--dry-run] | chunked [--timeout <secs>|--status] | migrate | verify
# approved: yes
# plan-cutover.sh — emergency store-IGNITION / full-store repair for the plan-tracking
# CRDT DAG (Plan 2026-07-29-plan-dag-hardening-self-triage, Phase 2, Decision D2;
# hard-gate plan 2026-08-02 D4: emergency-only on the land path).
#
# The 0.3.9 plan built the full import spine (plan-import.sh) but never ran it, so
# the git-bug store holds ZERO kind:plan bugs and every resolver falls through to
# SOURCE=file. This script IGNITES the store: it runs the idempotent `import` +
# `retro-label`, then runs plan-import.sh's round-trip report as the cutover GATE
# — the store may be trusted (SOURCE=gitbug) only if every imported plan's
# projection faithfully matches its file. Land happy path no longer always runs
# this: plan-tag-on-merge assert-first skips full migrate when the landing plan
# already asserts clean. Operators still run this by hand for empty/corrupt-store
# recovery.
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

set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly IMPORT="$DIR/plan-import.sh"
readonly RESOLVE="$DIR/plan-resolve.sh"
readonly MIGRATE="$DIR/plan-migrate.sh"

# Per-plan import timeout (seconds) for the chunked workaround. Overridable by env
# or --timeout so a bats fixture can drive a fast, deterministic timeout. `:=` only
# assigns when unset, so a caller/test that pre-set it is respected.
: "${CUTOVER_PLAN_TIMEOUT:=120}"

die() {
    echo "Error: $1" >&2
    exit 1
}

# Sourced AFTER die so the helper keeps this script's own die. Provides
# with_store_lock for the single direct git-bug read in `verify`.
# shellcheck source-path=SCRIPTDIR source=lib/gitbug-store-lock.sh
# shellcheck disable=SC1091  # sourced helper is followed under -x; plain gate cannot open it
source "$DIR/lib/gitbug-store-lock.sh"

# Single-source DATE_SLUG_RE for is_schedulable_label (Plan
# 2026-07-30-land-path-hardening Phase 6 / 2b206ff). Sourced for the grammar
# readonlys only — plan-labels.sh's CLI main is gated and does not run.
# shellcheck source-path=SCRIPTDIR source=plan-labels.sh
# shellcheck disable=SC1091
source "$DIR/plan-labels.sh"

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

# _read_slug_imported <slug> — print "yes" iff a kind:plan bug already carries
# slug:<slug>, else "no". Direct git-bug read; only ever called through
# with_store_lock (D1). Backs the chunked loop's resume (skip-done) check.
_read_slug_imported() {
    local slug="$1" n
    n="$(git bug bug --format json 2>/dev/null |
        jq --arg s "slug:$slug" \
            '[.[] | select(any(.labels[]?; . == $s))] | length' 2>/dev/null || echo 0)"
    [[ "${n:-0}" -gt 0 ]] && echo yes || echo no
}

# is_schedulable_label <basename> — true iff <basename> (a plan file's name minus
# .md) is a resolvable plan LABEL (a date-slug YYYY-MM-DD-kebab). A queued/unnumbered
# DRAFT that "claims no Dewey label and no version" has no label the importer can key
# on, so it is excluded from the ignition work-list and stays SOURCE=file by design
# (an Unchanged-behavior). DATE_SLUG_RE is sourced from plan-labels.sh (the single
# grammar source — Plan 2026-07-30-land-path-hardening Phase 6 / 2b206ff) so this
# filter and `plan-labels.sh emit slug` cannot drift.
is_schedulable_label() {
    [[ "$1" =~ $DATE_SLUG_RE ]]
}

# timeout_bin — the coreutils timeout binary (brew installs `timeout`; some hosts
# only have the g-prefixed `gtimeout`). Empty if neither is present; the chunked
# loop then runs each import unbounded (the resume+chunk mechanism still applies,
# just without the per-plan wall-clock bound).
timeout_bin() {
    if command -v timeout >/dev/null 2>&1; then
        printf 'timeout'
    elif command -v gtimeout >/dev/null 2>&1; then
        printf 'gtimeout'
    fi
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
        /opt/homebrew/bin/bash "$IMPORT" import --dry-run
        echo "# cutover: retro-label (dry-run)"
        /opt/homebrew/bin/bash "$IMPORT" retro-label --dry-run
        echo "# cutover: dry-run only — store unchanged"
        return 0
    fi

    # IGNITE: idempotent import + retro-label. Both are no-ops on a re-run.
    echo "# cutover: import"
    /opt/homebrew/bin/bash "$IMPORT" import
    echo "# cutover: retro-label"
    /opt/homebrew/bin/bash "$IMPORT" retro-label

    # GATE (post-import, D2/D9): every imported plan's projection must match its
    # file. round-trip exits non-zero on any MISMATCH; the store stays populated
    # (import is additive) but must not be trusted until the drift is resolved —
    # the SOURCE=file fallback keeps the tooling working meanwhile (grammar §D9).
    echo "# cutover: round-trip gate"
    /opt/homebrew/bin/bash "$IMPORT" round-trip ||
        die "round-trip gate FAILED after import — a projection drifted from its file; store populated but NOT to be trusted until resolved (SOURCE=file fallback stays live)"
    echo "# cutover: store ignited and round-trip clean"
}

# --- chunked (the deadlock workaround) --------------------------------------

# import_one_chunked <file> <timeout-secs> — import ONE plan in a fresh git-bug
# process, bounded by <timeout-secs>. Returns 0 on success, 124 on timeout (the
# coreutils timeout convention), or the import's own non-zero on failure. The
# import already serializes its own git-bug access on the shared store lock, so this
# does NOT re-wrap the lock (self-deadlock guard, D1).
import_one_chunked() {
    local file="$1" secs="$2" tb
    tb="$(timeout_bin)"
    if [[ -n "$tb" ]]; then
        "$tb" "$secs" /opt/homebrew/bin/bash "$IMPORT" import --file "$file" >/dev/null
    else
        # No timeout binary: run unbounded — chunk-per-process + resume still hold.
        /opt/homebrew/bin/bash "$IMPORT" import --file "$file" >/dev/null
    fi
}

cmd_chunked() {
    local secs="$CUTOVER_PLAN_TIMEOUT"
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --timeout) secs="${2:-}" && shift 2 ;;
            *) die "chunked: unknown argument '$1'" ;;
        esac
    done
    [[ "$secs" =~ ^[0-9]+$ ]] || die "chunked: --timeout must be a whole number of seconds (got '$secs')"
    gitbug_available || die "git-bug not available — cannot ignite the store"

    local repo files=() f
    repo="$(git rev-parse --show-toplevel)"
    # Drain the file list FIRST (never mapfile in a raw call; here in a script it is
    # safe, but while-read keeps the pattern uniform and guards the empty case).
    # Exclude INDEX.md and any un-labeled DRAFT (only a schedulable label is a plan
    # the importer can key on; the DRAFT stays SOURCE=file by design).
    while IFS= read -r f; do
        [[ -n "$f" ]] || continue
        is_schedulable_label "$(basename "$f" .md)" && files+=("$f")
    done < <(find "$repo/plans" -maxdepth 1 -name '*.md' ! -name 'INDEX.md' -print | LC_ALL=C sort)
    [[ ${#files[@]} -gt 0 ]] || die "chunked: no schedulable plan files under $repo/plans"

    local total=${#files[@]} done_n=0 skip_n=0 slug imported rc
    echo "# chunked cutover: ${total} plan file(s), per-plan timeout=${secs}s"
    for f in "${files[@]}"; do
        slug="$(basename "$f" .md)"
        # RESUME (skip-done): a plan already carrying a kind:plan bug is imported;
        # skip it so a re-run continues from the wedge. The read runs under the lock.
        imported="$(with_store_lock _read_slug_imported "$slug")"
        if [[ "$imported" == yes ]]; then
            echo "SKIP ${slug} (already imported)"
            skip_n=$((skip_n + 1))
            continue
        fi
        echo "IMPORT ${slug}"
        # FAIL-FAST + NAME THE WEDGE: on the first per-plan failure/timeout, STOP and
        # report exactly which plan wedged (D1/aa5d54f) — do not continue the loop.
        rc=0
        import_one_chunked "$f" "$secs" || rc=$?
        if [[ "$rc" -eq 124 ]]; then
            die "chunked: WEDGED on '${slug}' — import timed out after ${secs}s (git-bug 0.10.1 deadlock, aa5d54f). Re-run to resume; this plan is retried, prior plans are skipped."
        elif [[ "$rc" -ne 0 ]]; then
            die "chunked: FAILED on '${slug}' (import exit ${rc}). Re-run to resume from this plan."
        fi
        done_n=$((done_n + 1))
    done
    echo "# chunked cutover: imported ${done_n}, skipped ${skip_n} (of ${total})"

    # All plans imported in fresh processes; now the store-wide steps in this
    # process (retro-label + the round-trip gate), same as the single-shot cutover.
    echo "# chunked cutover: retro-label"
    /opt/homebrew/bin/bash "$IMPORT" retro-label
    echo "# chunked cutover: round-trip gate"
    /opt/homebrew/bin/bash "$IMPORT" round-trip ||
        die "round-trip gate FAILED after chunked import — a projection drifted from its file; store populated but NOT to be trusted until resolved (SOURCE=file fallback stays live)"
    echo "# chunked cutover: store ignited and round-trip clean"
}

# --- migrate (the gated live-migration entry point, D2/591b43b) -------------

# cmd_migrate — the ONE gated live-migration entry point. It runs the Phase 4
# per-plan VERIFIED loop (plan-migrate.sh) — chunk-per-fresh-process import +
# three-way verify, fail-fast + resumable — and then the store-wide round-trip
# report as the acceptance gate. Reachable for the in-plan dogfood (D2) and as the
# idempotent land-time backstop; replaces the read-only round-trip-only wiring
# (591b43b), which validated but never imported.
#
# GATE ORDER (mirrors cmd_cutover / cmd_chunked): the verified loop runs FIRST, then
# round-trip. round-trip reports MISMATCH for a not-yet-imported plan, so it cannot
# precede the migration; its role is to assert every imported plan's projection still
# matches its file once the store is populated (grammar §D9).
#
# LOCKING (D1): plan-migrate.sh and plan-import.sh each serialize their own git-bug
# access on the shared store lock, so this parent does NOT re-wrap the lock around
# them (self-deadlock guard — flock is not reentrant across separate opens).
cmd_migrate() {
    local secs="$CUTOVER_PLAN_TIMEOUT" resume_log=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --timeout) secs="${2:-}" && shift 2 ;;
            --resume-log) resume_log="${2:-}" && shift 2 ;;
            *) die "migrate: unknown argument '$1'" ;;
        esac
    done
    [[ "$secs" =~ ^[0-9]+$ ]] || die "migrate: --timeout must be a whole number of seconds (got '$secs')"
    gitbug_available || die "git-bug not available — cannot migrate the store"

    # VERIFIED LOOP (Phase 4): import + three-way-verify one plan at a time; fail-fast
    # on the first wedge (naming the plan), resumable on re-run. Its own non-zero exit
    # already names the wedged plan and tells the operator to re-run to resume.
    echo "# migrate: verified per-plan loop (import + three-way verify)"
    if [[ -n "$resume_log" ]]; then
        /opt/homebrew/bin/bash "$MIGRATE" --timeout "$secs" --resume-log "$resume_log"
    else
        /opt/homebrew/bin/bash "$MIGRATE" --timeout "$secs"
    fi

    # GATE (post-migration, D9): every imported plan's projection must still match its
    # file. A MISMATCH means the store is populated but not to be trusted until the
    # drift is resolved; the SOURCE=file fallback keeps the tooling working meanwhile.
    echo "# migrate: round-trip gate"
    /opt/homebrew/bin/bash "$IMPORT" round-trip ||
        die "round-trip gate FAILED after migration — a projection drifted from its file; store populated but NOT to be trusted until resolved (SOURCE=file fallback stays live)"
    echo "# migrate: store migrated and round-trip clean"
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
        src="$(/opt/homebrew/bin/bash "$RESOLVE" "$plan" | sed -n 's/^SOURCE=//p')"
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
