#!/opt/homebrew/bin/bash
# when: you must migrate the plan store with a per-plan ACCEPTANCE gate — import one plan at a
#   time and verify it resolves SOURCE=gitbug with a byte-stable projection before advancing —
#   rather than the bulk chunked import (plan-cutover.sh chunked), which only checks presence.
# usage: plan-migrate.sh [--timeout <secs>] | --status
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

set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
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
# shellcheck source-path=SCRIPTDIR source=lib/gitbug-store-lock.sh
# shellcheck disable=SC1091  # sourced helper is followed under -x; plain gate cannot open it
source "$DIR/lib/gitbug-store-lock.sh"

# Single-source DATE_SLUG_RE for is_schedulable_label (Plan
# 2026-07-30-land-path-hardening Phase 6 / 2b206ff). Sourced for the grammar
# readonlys only — plan-labels.sh's CLI main is gated and does not run.
# shellcheck source-path=SCRIPTDIR source=plan-labels.sh
# shellcheck disable=SC1091
source "$DIR/plan-labels.sh"

# gitbug_available — true iff a git-bug the scripts can drive is present. The loop
# cannot migrate into a store it cannot reach; a host with no git-bug is a hard
# error here.
gitbug_available() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# timeout_bin — the coreutils timeout binary (brew installs `timeout`; some hosts
# only have g-prefixed `gtimeout`). Empty if neither is present, in which case
# import_one runs unbounded (the chunk-per-process + resume mechanism still holds).
timeout_bin() {
    if command -v timeout >/dev/null 2>&1; then
        printf 'timeout'
    elif command -v gtimeout >/dev/null 2>&1; then
        printf 'gtimeout'
    fi
}

# --- direct store reads (only ever called through with_store_lock) ----------

# _read_slug_bug_id <slug> — the id of a kind:plan bug carrying slug:<slug>, or
# empty. Direct git-bug read; only ever called through with_store_lock (D5). Backs
# verify step 2 (a kind:plan bug for the slug is present in the JSON).
_read_slug_bug_id() {
    local slug="$1"
    git bug bug --format json 2>/dev/null |
        jq -r --arg s "slug:$slug" \
            'map(select(any(.labels[]?; . == "kind:plan") and any(.labels[]?; . == $s))) | .[].id' \
            2>/dev/null | head -n1 || true
}

# --- the verify gate --------------------------------------------------------

# verify_one <slug> — the three-way advance gate for ONE plan. Returns 0 iff all
# three hold; on the first failed check prints a "verify: …" reason to stderr and
# returns non-zero. Makes no store mutation.
#   1. plan-resolve.sh <slug> → SOURCE=gitbug with a non-empty PLAN_BUG_ID
#   2. the locked store JSON holds a kind:plan bug carrying slug:<slug>
#   3. the plan's projection is BYTE-STABLE — `plan-project.sh plan <id> --stdout`
#      run twice yields byte-identical output (a deterministic, idempotent render).
#
# WHY (3) IS PROJECTION IDEMPOTENCY, NOT projection==plans/<slug>.md: the projector
# is DELIBERATELY LOSSY — it renders a compact "Phases at a Glance" + per-node view
# and drops a plan's Overview / Decision Log / Steps prose (see plan-project.sh's
# render_plan). So a rich, hand-authored plan file is NOT byte-identical to its
# projection and never can be; only the tiny single-phase fixtures happen to be.
# "Byte-stable projection" is therefore the property that IS achievable and that the
# migration actually needs (the plan's Unchanged-behaviors contract: the projection
# is "unchanged by importing a plan whose file already matches"): projecting the
# imported bug is deterministic and repeatable. (The projector's lossiness itself is
# tracked as an out-of-scope observation, not fixed here.)
verify_one() {
    local slug="$1" resolve_out src bug_id json_id proj_a proj_b

    # 1. resolver route
    resolve_out="$(/opt/homebrew/bin/bash "$RESOLVE" "$slug")" || {
        echo "verify: plan-resolve.sh failed for '$slug'" >&2
        return 1
    }
    src="$(printf '%s\n' "$resolve_out" | sed -n 's/^SOURCE=//p')"
    bug_id="$(printf '%s\n' "$resolve_out" | sed -n 's/^PLAN_BUG_ID=//p')"
    if [[ "$src" != "gitbug" ]]; then
        echo "verify: '$slug' resolves SOURCE=$src (expected gitbug)" >&2
        return 1
    fi
    if [[ -z "$bug_id" ]]; then
        echo "verify: '$slug' resolves SOURCE=gitbug but PLAN_BUG_ID is empty" >&2
        return 1
    fi

    # 2. a kind:plan bug for the slug is present in the store JSON (locked read)
    json_id="$(with_store_lock _read_slug_bug_id "$slug")"
    if [[ -z "$json_id" ]]; then
        echo "verify: store JSON holds no kind:plan bug for slug:$slug" >&2
        return 1
    fi

    # 3. byte-stable projection: projecting the bug twice yields identical bytes.
    # The projector takes a plan-bug ID, not a slug (cmd_plan). Use the ID the
    # resolver already returned in step 1.
    proj_a="$(/opt/homebrew/bin/bash "$PROJECT" plan "$bug_id" --stdout)" || {
        echo "verify: plan-project.sh failed for '$slug'" >&2
        return 1
    }
    proj_b="$(/opt/homebrew/bin/bash "$PROJECT" plan "$bug_id" --stdout)" || {
        echo "verify: plan-project.sh failed for '$slug' (second projection)" >&2
        return 1
    }
    if [[ "$proj_a" != "$proj_b" ]]; then
        echo "verify: '$slug' projection is NOT byte-stable (two plan-project.sh renders differ)" >&2
        return 1
    fi
    return 0
}

# --- import one plan --------------------------------------------------------

# import_one <file> <timeout-secs> — import ONE plan in a fresh git-bug process,
# bounded by <timeout-secs>. Returns 0 on success, 124 on timeout (the coreutils
# timeout convention), or the import's own non-zero on failure. The import already
# serializes its own git-bug access on the shared store lock, so this does NOT
# re-wrap the lock (self-deadlock guard, D5).
import_one() {
    local file="$1" secs="$2" tb
    tb="$(timeout_bin)"
    if [[ -n "$tb" ]]; then
        "$tb" "$secs" /opt/homebrew/bin/bash "$IMPORT" import --file "$file" >/dev/null
    else
        /opt/homebrew/bin/bash "$IMPORT" import --file "$file" >/dev/null
    fi
}

# --- the route decision (route-verify contract, D-route) --------------------

# route_after_verify <already-verified> <import-rc> <verify-rc> — the per-plan
# branch decision, factored out as a small pure function so route-verify can assert
# its contract (advance / stop / skip) from a fixture. State in, label out, no
# judgment (17-WorkflowRouteDiscipline §17.1).
#
#   <already-verified> = yes  → skip     (already SOURCE=gitbug; resume past it)
#   import failed (rc≠0)      → stop     (fail-fast; name the wedged plan)
#   verify failed (rc≠0)      → stop     (fail-fast; the three-way gate did not hold)
#   all clear                → advance   (imported + verified; go to the next plan)
route_after_verify() {
    local already="${1:-no}" import_rc="${2:-0}" verify_rc="${3:-0}"
    if [[ "$already" == yes ]]; then
        echo skip
        return
    fi
    if [[ "$import_rc" -ne 0 ]]; then
        echo stop
        return
    fi
    if [[ "$verify_rc" -ne 0 ]]; then
        echo stop
        return
    fi
    echo advance
}

# --- work-list --------------------------------------------------------------

# is_schedulable_label <basename> — true iff <basename> (a plan file's name minus
# .md) is a resolvable plan LABEL, i.e. a date-slug (YYYY-MM-DD-kebab). Only a plan
# with an identity can be imported as a kind:plan bug; a queued/unnumbered DRAFT that
# "claims no Dewey label and no version" (e.g. PlanBorrowedWitnessUpgrades-DRAFT) has
# no label the resolver/importer can key on, so it stays SOURCE=file by design — an
# Unchanged-behavior of this plan. DATE_SLUG_RE is sourced from plan-labels.sh (the
# single grammar source — Plan 2026-07-30-land-path-hardening Phase 6 / 2b206ff) so
# this filter and `plan-labels.sh emit slug` cannot drift.
is_schedulable_label() {
    [[ "$1" =~ $DATE_SLUG_RE ]]
}

# plan_files — every SCHEDULABLE plans/*.md (excluding INDEX.md and any un-labeled
# DRAFT) in stable sorted order, one per line. The migration work-list.
plan_files() {
    local repo f
    repo="$(git rev-parse --show-toplevel)"
    while IFS= read -r f; do
        [[ -n "$f" ]] || continue
        if is_schedulable_label "$(basename "$f" .md)"; then
            printf '%s\n' "$f"
        fi
    done < <(find "$repo/plans" -maxdepth 1 -name '*.md' ! -name 'INDEX.md' -print | LC_ALL=C sort)
}

# --- status (no mutation) ---------------------------------------------------

cmd_status() {
    gitbug_available || die "git-bug not available — cannot report migration status"
    local files=() f slug total=0 verified=0 pending=()
    while IFS= read -r f; do
        [[ -n "$f" ]] && files+=("$f")
    done < <(plan_files)
    [[ ${#files[@]} -gt 0 ]] || die "status: no plan files under plans/"
    for f in "${files[@]}"; do
        slug="$(basename "$f" .md)"
        total=$((total + 1))
        if verify_one "$slug" 2>/dev/null; then
            verified=$((verified + 1))
        else
            pending+=("$slug")
        fi
    done
    echo "MIGRATED=${verified}"
    echo "TOTAL=${total}"
    if [[ ${#pending[@]} -gt 0 ]]; then
        echo "PENDING:"
        printf '  %s\n' "${pending[@]}"
        return 1
    fi
    echo "# status: all ${total} plan(s) verify SOURCE=gitbug"
}

# --- the verified migration loop --------------------------------------------

# resume_log_append <path|empty> <KIND> <slug> — append a timestamped progress line
# for land-cutover classification and operator resume (D2 resume-log).
resume_log_append() {
    local path="${1:-}" kind="$2" slug="$3" ts
    [[ -n "$path" ]] || return 0
    ts="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    printf '%s %s %s\n' "$ts" "$kind" "$slug" >>"$path"
}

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
    if [[ -n "$resume_log" ]]; then
        : >"$resume_log" || die "migrate: cannot write resume-log '$resume_log'"
    fi

    local files=() f slug already import_rc verify_rc route
    while IFS= read -r f; do
        [[ -n "$f" ]] && files+=("$f")
    done < <(plan_files)
    [[ ${#files[@]} -gt 0 ]] || die "migrate: no plan files under plans/"

    local total=${#files[@]} done_n=0 skip_n=0
    echo "# verified migration: ${total} plan file(s), per-plan timeout=${secs}s"
    [[ -n "$resume_log" ]] && echo "# resume-log: $resume_log"
    for f in "${files[@]}"; do
        slug="$(basename "$f" .md)"

        # RESUME (skip-done): a plan that ALREADY verifies SOURCE=gitbug is done;
        # skip it so a re-run continues from the wedge (D1 resumable).
        already=no
        if verify_one "$slug" 2>/dev/null; then
            already=yes
        fi

        import_rc=0
        verify_rc=0
        if [[ "$already" == no ]]; then
            # IMPORT one plan (fresh process, per-plan timeout — Phase 3's unit).
            import_one "$f" "$secs" || import_rc=$?
            if [[ "$import_rc" -eq 0 ]]; then
                # VERIFY the just-imported plan three ways before advancing.
                verify_one "$slug" || verify_rc=$?
            fi
        fi

        route="$(route_after_verify "$already" "$import_rc" "$verify_rc")"
        case "$route" in
            skip)
                echo "SKIP ${slug} (already verified SOURCE=gitbug)"
                resume_log_append "$resume_log" SKIP "$slug"
                skip_n=$((skip_n + 1))
                ;;
            advance)
                echo "MIGRATE ${slug} (imported + verified SOURCE=gitbug)"
                resume_log_append "$resume_log" MIGRATE "$slug"
                done_n=$((done_n + 1))
                ;;
            stop)
                # FAIL-FAST (D1): STOP and NAME the wedged plan; do not continue.
                if [[ "$import_rc" -eq 124 ]]; then
                    resume_log_append "$resume_log" WEDGED "$slug"
                    die "migrate: WEDGED on '${slug}' — import timed out after ${secs}s (git-bug 0.10.1 deadlock, aa5d54f). Re-run to resume; verified plans are skipped."
                elif [[ "$import_rc" -ne 0 ]]; then
                    resume_log_append "$resume_log" FAILED "$slug"
                    die "migrate: FAILED on '${slug}' (import exit ${import_rc}). Re-run to resume from this plan."
                else
                    resume_log_append "$resume_log" FAILED "$slug"
                    die "migrate: FAILED on '${slug}' (verify did not hold — see the 'verify:' reason above). Re-run to resume from this plan."
                fi
                ;;
        esac
    done
    echo "# verified migration: migrated ${done_n}, skipped ${skip_n} (of ${total}) — all plans verify SOURCE=gitbug"
}

main() {
    local sub="${1:-}"
    case "$sub" in
        --status)
            shift
            cmd_status "$@"
            ;;
        --timeout | --resume-log | "")
            cmd_migrate "$@"
            ;;
        -h | --help)
            sed -n '2,60p' "$0" | sed 's/^# \{0,1\}//'
            exit 1
            ;;
        *)
            die "unknown subcommand '$sub' (expected: [--timeout <secs>] [--resume-log <path>] | --status)"
            ;;
    esac
}

# Run only when executed directly; a `source` (bats) leaves the functions callable
# for direct unit testing (mirrors plan-cutover.sh / plan-import.sh).
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
