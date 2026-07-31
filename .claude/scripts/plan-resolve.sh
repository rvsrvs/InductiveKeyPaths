#!/opt/homebrew/bin/bash
# when: a plan-tracking consumer must decide whether a plan's state comes from git-bug or the
#   file fallback — `eval` this to get SOURCE (gitbug|file), PLAN_BUG_ID, and PLAN_FILE from one
#   place, so every consumer branches identically instead of re-implementing the routing.
# usage: eval "$(plan-resolve.sh <plan-id>)"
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

set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PARSE_PLAN_ID="$DIR/parse-plan-id.sh"

# The git-bug reads below serialize on the SAME shared store lock as the write path
# (with_store_lock): git-bug 0.10.1's read blocks under concurrent store access, so
# an unlocked resolve running against a plan-bug.sh write can deadlock (Plan
# 2026-07-29-plan-dag-hardening-self-triage, Phase 1, D1). This script defines no die
# of its own, so the helper's die is used.
# shellcheck source-path=SCRIPTDIR source=lib/gitbug-store-lock.sh
# shellcheck disable=SC1091  # sourced helper is followed under -x; plain gate cannot open it
source "$DIR/lib/gitbug-store-lock.sh"

# Sourced for its `all_bug_ids` primitive — the single canonical `refs/bugs/*` scan
# (Phase 2, D3) the slug lookup below reuses instead of the stale-index
# `git bug bug --format json`. Sourcing only defines functions (enumerate's `main`
# is BASH_SOURCE-guarded); its idempotent re-source of the lock lib is a no-op here.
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
# empty. Uses the canonical projector filter (Phase 0 spike): a kind:plan bug
# whose slug: label matches. git-bug being absent, or the store empty, both
# yield empty — SOURCE then falls back to file, keeping the tooling working on a
# host with no git-bug or a not-yet-populated store.
# _read_plan_bug <slug> — the id of a `kind:plan` bug carrying slug:<slug>, or
# empty. Enumeration is a DIRECT `refs/bugs/*` scan (via the shared
# plan-bug-enumerate.sh `all_bug_ids` primitive), NOT the whole-store
# `git bug bug --format json` whose bleve index is stale/incomplete on git-bug
# 0.10.1 (bug aaf8251, Phase 2 D3). Factored out so it runs under with_store_lock:
# the ref scan is lock-free, and each per-bug `git bug bug show` runs under the held
# lock (called only through plan_bug_for's wrapper), so it is NOT re-wrapped.
_read_plan_bug() {
    local slug="$1" id match
    while IFS= read -r id; do
        [[ -n "$id" ]] || continue
        match="$(git bug bug show "$id" --format json 2>/dev/null |
            jq -r --arg s "slug:$slug" \
                'select(any(.labels[]?; . == "kind:plan") and any(.labels[]?; . == $s)) | .id' \
                2>/dev/null || true)"
        if [[ -n "$match" ]]; then
            printf '%s' "$match"
            return 0
        fi
    done < <(all_bug_ids)
}

plan_bug_for() {
    local slug="$1"
    # git-bug being absent (or the store empty) yields empty → SOURCE falls back to
    # file. This availability guard runs OUTSIDE the lock so a host with no git-bug
    # never blocks on flock over a store it cannot read.
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; } ||
        return 0
    with_store_lock _read_plan_bug "$slug"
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
