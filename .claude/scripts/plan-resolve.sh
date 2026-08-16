#!/usr/bin/env bash
# when: a plan-tracking consumer must decide whether a plan's state comes from git-bug or the
#   file fallback — `eval` this to get SOURCE (gitbug|file), PLAN_BUG_ID, and PLAN_FILE from one
#   place, so every consumer branches identically instead of re-implementing the routing.
# usage: eval "$(plan-resolve.sh <plan-id>)"
# portability: any
# approved: yes
# plan-resolve.sh — the CUTOVER routing point for the plan-tracking CRDT DAG
# (Plan 2026-07-28-plans-as-a-git-bug-backed-crdt-dag, Phase 5).
#
# After cutover the plan/phase tooling sources state from the git-bug graph
# (Decision Log D6: a plan is a `kind:plan` bug, the files are generated
# projections). But migration is ADDITIVE and REVERSIBLE (D9): a plan that has
# not yet been imported has no plan-bug, and the file-based path must keep
# working unchanged. This one script owns that single routing decision so every
# rewired consumer (plan-index.sh, plan-log.sh, detect-plan-state.sh,
# plan-final-tag.sh) branches identically and the route-verify fixture asserts
# the branch from one place — the Repeatable-process principle.
#
# Given a dual-form plan label (Plan 3.8: a date-slug `YYYY-MM-DD-kebab` or a
# deprecated Dewey id `N`/`N.M`), it resolves BOTH the git-bug path and the file
# path, then reports which SOURCE a consumer should use:
#
#   SOURCE=gitbug  — a `kind:plan` bug carrying slug:<label> exists; the git-bug
#                    graph is authoritative. PLAN_BUG_ID is that bug's id.
#   SOURCE=file    — no plan-bug for this label (not yet imported, or a Dewey
#                    label with no slug: form); fall back to the file path.
#
# Only a date-slug label can carry a slug: plan-bug (the slug: grammar requires
# the date form), so a Dewey label always resolves SOURCE=file — the reversible
# fallback for the residual Dewey plans that were never migrated.
#
# Output (machine-readable, on stdout), always all four lines:
#   PLAN=<label>
#   PLAN_FILE=<bare file name — <slug>.md or PlanN.md, no plans/ prefix>
#   SOURCE=gitbug|file
#   PLAN_BUG_ID=<git-bug id>        (empty when SOURCE=file)
#
# Exit: 0 on success; 1 on a malformed label (propagated from parse-plan-id.sh).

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

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PARSE_PLAN_ID="$DIR/parse-plan-id.sh"

# Reads use the shared snapshot (gitbug_snapshot_all) — one bulk git-bug call per
# session instead of one git bug bug show per bug. The snapshot lib sources
# gitbug-store-lock.sh, so with_store_lock is available even though this script
# no longer calls it directly.
# shellcheck disable=SC1091  # sourced helper is followed under -x; plain gate cannot open it
source "${HARNESS_LIB_GITBUG_SNAPSHOT:=$(harness exec --path lib/gitbug-snapshot.sh)}"
export HARNESS_LIB_GITBUG_SNAPSHOT

# Sourced for backward-compat only: callers / bats tests that source plan-resolve.sh
# and use all_bug_ids or _read_bug_json still find them. enumerate's `main` is
# BASH_SOURCE-guarded so no execution side-effect. Its gitbug-snapshot.sh source
# is idempotent (guarded).
# shellcheck source-path=SCRIPTDIR source=plan-bug-enumerate.sh
# shellcheck disable=SC1091  # sourced helper is followed under -x; plain gate cannot open it
source "$DIR/plan-bug-enumerate.sh"

if [[ $# -ne 1 || -z "${1:-}" ]]; then
    echo "Usage: plan-resolve.sh <plan-id>" >&2
    exit 1
fi
PLAN_ID="$1"

# Resolve the bare file name via the shared dual-form resolver (Plan 3.8). A
# malformed id exits 1 there and propagates out unchanged.
PLAN_FILE="$(/opt/homebrew/bin/bash "$PARSE_PLAN_ID" "$PLAN_ID" | sed -n 's/^PLAN_FILE=//p')"

# plan_bug_for <slug> — the id of a `kind:plan` bug carrying slug:<slug>, or
# empty. Uses the shared snapshot (gitbug_snapshot_all): one bulk read per session
# instead of a per-ref git bug bug show loop. git-bug being absent or the store
# empty yields empty — SOURCE then falls back to file.
_read_plan_bug() {
    local slug="$1" all_json
    all_json="$(gitbug_snapshot_all 2>/dev/null)" || return 0
    [[ -n "$all_json" ]] || return 0
    printf '%s' "$all_json" | jq -r --arg s "slug:$slug" \
        '.[] | select(any(.labels[]?; . == "kind:plan") and any(.labels[]?; . == $s)) | .id' \
        2>/dev/null | head -n1
}

plan_bug_for() {
    local slug="$1"
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; } ||
        return 0
    _read_plan_bug "$slug"
}

# The slug: label is exactly the date-slug label; a Dewey label has no slug form,
# so only a date-slug can match a plan-bug. The bare file name for a date-slug is
# `<slug>.md`, so the slug is the file stem.
SLUG=""
if [[ "$PLAN_ID" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9-]+$ ]]; then
    SLUG="$PLAN_ID"
fi

PLAN_BUG_ID=""
if [[ -n "$SLUG" ]]; then
    PLAN_BUG_ID="$(plan_bug_for "$SLUG")"
fi

if [[ -n "$PLAN_BUG_ID" ]]; then
    SOURCE="gitbug"
else
    SOURCE="file"
fi

echo "PLAN=${PLAN_ID}"
echo "PLAN_FILE=${PLAN_FILE}"
echo "SOURCE=${SOURCE}"
echo "PLAN_BUG_ID=${PLAN_BUG_ID}"
