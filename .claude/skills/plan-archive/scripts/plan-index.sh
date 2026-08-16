#!/usr/bin/env bash
# plan-index.sh — Manage plans/INDEX.md
#
# INDEX.md columns: | Plan | Title | Version | Status | Tag |
# A plan ID is a LABEL — a date-slug (YYYY-MM-DD-kebab, Plan 3.8) or a Dewey id
# (deprecated). Its version is data written on completion, NOT derived from the ID
# (see Plan 3.2, D1/D4). Version is "— (pending)" until the plan lands; the declared
# release bump kind lives in the plan file's `> **Release:**` header, not in INDEX.
# Rows (whole-store projection via plan-project.sh index): plan date from the
# date-slug, then landed semver ascending, pending last (slug tie-break).
# File-path hybrid path keeps mixed-form insert order (date-slugs chronologically,
# residual Dewey after dated slugs — OQ2).
#
# Post-cutover (Plan 2026-07-28-plans-as-a-git-bug-backed-crdt-dag, Phase 5, D6):
# when the `kind:plan` store is WHOLE (its bug count equals the on-disk count of
# *schedulable* plans/*.md — date-slug basenames only; see gitbug_is_source below),
# INDEX.md is a GENERATED PROJECTION — every command delegates to
# .claude/scripts/plan-project.sh index (which renders every kind:plan row from
# labels + tags), so INDEX is never hand-maintained. The file-based commands below
# stay as the reversible fallback (D9) whenever the store is empty OR only
# partially populated (a fresh clone, a mid-migration store, or residual Dewey
# plans never migrated) — a partial store must NEVER regenerate the whole file,
# or it drops the file-only rows (Plan 2026-07-30-land-path-hardening, D1; bug
# 327a9c3, a recurrence of the 0.3.10 28-row wipe 8b0f94a). Design drafts and other
# non-date-slug files under plans/ do not inflate the denominator (bug 081caaf;
# Plan 2026-07-30-index-master-only-land-fill D3).
#
# Commands:
#   init                                   Create plans/INDEX.md if missing
#   add <id> <title> --release <kind>      Insert an in-progress row (sorted),
#                                          Version "— (pending)" (kind → plan file)
#   add <id> <title> <version>             Back-compat form: literal version
#   complete <id> <tag_url>                Fill Version from the tag URL, mark complete
#   set-row <id> <tag_url>                 ADDITIVE single-row edit: fill exactly one
#                                          row's Version/Status/Tag from the tag URL,
#                                          in place, NEVER regenerating the whole file.
#                                          Reachable even under partial gitbug ignition
#                                          (bypasses the whole-file regen short-circuit
#                                          for this path only) — the reusable CLI the
#                                          land path fills its row with, so a 2-of-N
#                                          store never drops the file-only rows (D4).
#   check                                  Exit 0 if each tagged row's Version matches its
#                                          tag URL and status is complete; exit 1 with diff
#   repair [--dry-run]                     Fix rows whose Version/status disagree with their
#                                          recorded tag URL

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

REPO=$(git rev-parse --show-toplevel)
INDEX="$REPO/plans/INDEX.md"
PLANS_DIR="$REPO/plans"
PROJECT="$REPO/.claude/scripts/plan-project.sh"

# The kind:plan count read in gitbug_is_source below serializes on the ONE shared
# store lock: git-bug 0.10.1's read path blocks under concurrent store access, so
# an unlocked read here running against a concurrent plan-bug.sh write can deadlock
# (Plan 2026-07-29-verified-git-bug-store-migration-and-mechanical-land, Phase 1;
# bug 809dfaf). The delegated `plan-project.sh index` regens each take their own
# lock internally; this script holds no outer lock, so wrapping the single read
# here does not re-wrap / self-deadlock.
# Helpers from this script's install tree (not $REPO): hermetic bats may checkout
# a base commit that lacks .claude/ symlinks, and post-merge index-fill does the
# same when creating index-fill/* from origin/master.
_PLAN_INDEX_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source-path=SCRIPTDIR source=../../../scripts/lib/gitbug-store-lock.sh
# shellcheck disable=SC1091  # sourced helper is followed under -x; plain gate cannot open it
source "${HARNESS_LIB_GITBUG_STORE_LOCK:=$(harness exec --path lib/gitbug-store-lock.sh)}"
export HARNESS_LIB_GITBUG_STORE_LOCK

# DATE_SLUG_RE from the single grammar source (plan-labels.sh).
# shellcheck source-path=SCRIPTDIR source=../../../scripts/plan-labels.sh
# shellcheck disable=SC1091  # grammar source followed under -x; plain gate cannot open it
source "$_PLAN_INDEX_DIR/../../../scripts/plan-labels.sh"
# shellcheck source-path=SCRIPTDIR source=lib/plan-index-lib.sh
# shellcheck disable=SC1091
source "$_PLAN_INDEX_DIR/lib/plan-index-lib.sh"
# shellcheck source-path=SCRIPTDIR source=lib/plan-index-merge-lib.sh
# shellcheck disable=SC1091
source "$_PLAN_INDEX_DIR/lib/plan-index-merge-lib.sh"
# shellcheck source-path=SCRIPTDIR source=lib/plan-index-cmd-lib.sh
# shellcheck disable=SC1091
source "$_PLAN_INDEX_DIR/lib/plan-index-cmd-lib.sh"
# shellcheck source-path=SCRIPTDIR source=lib/plan-index-union-lib.sh
# shellcheck disable=SC1091
source "$_PLAN_INDEX_DIR/lib/plan-index-union-lib.sh"

cmd="${1:-}"
shift || true

# --- generated-projection short-circuit (D6) --------------------------------
# When git-bug is the source of truth, INDEX.md is regenerated wholesale from the
# graph. init/add/complete become no-ops on the file (the row is derived, never
# hand-inserted); check/repair regenerate and compare. A single regenerate covers
# every command, so the file-based row surgery below runs only in the fallback.
if gitbug_is_source; then
    case "$cmd" in
        init | add)
            /opt/homebrew/bin/bash "$PROJECT" index >/dev/null
            echo "plans/INDEX.md regenerated from the kind:plan git-bug graph" >&2
            exit 0
            ;;
        complete)
            # Landing stamps landed: on the plan-bug (plan-bug.sh land); the row's
            # version/tag are then derived. Regenerate to reflect it.
            /opt/homebrew/bin/bash "$PROJECT" index >/dev/null
            echo "plans/INDEX.md regenerated (version/tag derived from landed: label)" >&2
            exit 0
            ;;
        check)
            # Consistent by construction: the projection IS the source. A drifted
            # committed file is repaired by regenerating; check reports the diff.
            local_tmp="$(mktemp)"
            /opt/homebrew/bin/bash "$PROJECT" index --stdout >"$local_tmp"
            if [[ -f "$INDEX" ]] && diff -q "$INDEX" "$local_tmp" >/dev/null 2>&1; then
                rm -f "$local_tmp"
                echo "plans/INDEX.md matches the kind:plan projection"
                exit 0
            fi
            rm -f "$local_tmp"
            echo "plans/INDEX.md drifted from the projection; run 'plan-index.sh repair'" >&2
            exit 1
            ;;
        repair)
            /opt/homebrew/bin/bash "$PROJECT" index >/dev/null
            echo "plans/INDEX.md regenerated from the kind:plan git-bug graph"
            exit 0
            ;;
        # set-row is DELIBERATELY absent from this short-circuit (D4): it is the
        # additive single-row edit that MUST run even under partial ignition, when
        # a whole-file regen from a 2-of-N store would drop the file-only rows (the
        # 0.3.10 wipe, bug 8b0f94a). It falls through to the additive path below.
        *) : ;; # fall through to the file-based / additive path below
    esac
fi

case "$cmd" in
    init) do_init ;;
    add) do_add "$@" ;;
    complete) do_complete "$@" ;;
    set-row) do_set_row "$@" ;;
    merge-resolve) do_merge_resolve "$@" ;;
    check) do_repair --dry-run ;;
    repair) do_repair "${@}" ;;
    *)
        cat >&2 <<'USAGE'
Usage: plan-index.sh <command> [args]

Commands:
  init                                   Create plans/INDEX.md if missing
  add <id> <title> --release <kind>      Insert in-progress row (pending version)
  add <id> <title> <version>             Back-compat: literal version
  complete <id> <tag_url>                Fill Version from tag URL, mark complete
  set-row <id> <tag_url>                 Additive single-row edit under ignition
  merge-resolve [--ours f] [--theirs f] [--out f]
                                         Union-merge INDEX rows by plan id (no regen)
  check                                  Verify each tagged row matches its tag URL
  repair [--dry-run]                     Fix stale rows (--dry-run to preview)
USAGE
        exit 1
        ;;
esac
