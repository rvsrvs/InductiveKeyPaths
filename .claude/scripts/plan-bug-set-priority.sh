#!/usr/bin/env bash
# when: you need to set the priority label (P0–P3) on a kind:bug entry in the git-bug store —
#   removes all existing priority:* labels and writes the single authoritative priority:P<n> label.
# usage: plan-bug-set-priority.sh <bugId> <P0|P1|P2|P3>
# portability: any
# approved: yes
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
# plan-bug-set-priority.sh — idempotent priority-label writer for kind:bug entries
# (Plan 2026-08-09-issue-triage-persistence-design, Phase 1).
#
# Standardizes on the priority:P0–priority:P3 convention (Priority Label Convention
# in the design spec). Any pre-existing priority:high / priority:med / priority:low
# labels on a bug are stripped on first contact, and the single canonical
# priority:P<n> label is written.
#
# Concurrency: every label mutation runs through with_gitbug_lock (retry on
# transient store contention) so no two concurrent callers corrupt the label set.
# The git-bug read path (to enumerate current labels) runs under with_store_lock to
# avoid the read-deadlock class documented in the store-lock library header.
#
# Idempotency:
#   - Removing an absent label is treated as success (git-bug exit 0 on no-op rm).
#   - Adding an already-present label is treated as success (git-bug exit 0 on no-op new).
#   Therefore running this script twice with the same arguments is safe and produces
#   the same label state.
#
# Exits:
#   0 — priority label set (or was already correct).
#   1 — bad arguments (unknown priority, or missing bug ID).
#   1 — bug ID does not exist in the store.
#
# Usage
# -----
#   plan-bug-set-priority.sh <bugId> <P0|P1|P2|P3>
#       → removes every priority:* label on <bugId> then adds priority:<P>.
#
# Exit: 0 on success; 1 on bad arguments or git-bug error.

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

die() {
    echo "Error: $1" >&2
    exit 1
}

# shellcheck disable=SC1091  # sourced helper is followed under -x; plain gate cannot open it
source "${HARNESS_LIB_GITBUG_STORE_LOCK:=$(harness exec --path lib/gitbug-store-lock.sh)}"
export HARNESS_LIB_GITBUG_STORE_LOCK

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# usage_and_exit — print usage and exit 1.
usage_and_exit() {
    sed -n '2,5p' "$0" | sed 's/^# \{0,1\}//'
    exit 1
}

# main -----------------------------------------------------------------------

[[ $# -ge 1 ]] || usage_and_exit

BUG_ID="${1:-}"
PRIORITY="${2:-}"

[[ -n "$BUG_ID" ]] || die "bug ID is required as the first argument"
[[ -n "$PRIORITY" ]] || die "priority is required as the second argument (P0|P1|P2|P3)"

# Validate priority value.
case "$PRIORITY" in
    P0 | P1 | P2 | P3) ;;
    *)
        die "unknown priority '$PRIORITY' — must be one of: P0 P1 P2 P3"
        ;;
esac

gitbug_available || die "git-bug not available (install via brew install git-bug)"

# Verify the bug exists by reading its current labels. This runs under the store
# lock so no concurrent mutation invalidates the freshly read label set.
CURRENT_LABELS="$(with_store_lock git bug bug show --field labels "$BUG_ID" 2>/dev/null)" ||
    die "bug '$BUG_ID' not found in the git-bug store (or git-bug error)"

# Collect priority:* labels currently on the bug.
PRIORITY_LABELS=()
while IFS= read -r label; do
    [[ "$label" == priority:* ]] && PRIORITY_LABELS+=("$label")
done <<<"$CURRENT_LABELS"

# Remove every existing priority:* label. Each rm runs under with_gitbug_lock
# (retry on transient contention). Absence is treated as success.
for old_label in "${PRIORITY_LABELS[@]+"${PRIORITY_LABELS[@]}"}"; do
    if [[ "$old_label" != "priority:$PRIORITY" ]]; then
        with_gitbug_lock git bug bug label rm "$BUG_ID" "$old_label" ||
            die "failed to remove label '$old_label' from bug '$BUG_ID'"
    fi
done

# Add the new priority label. with_gitbug_lock makes this atomic w.r.t. other
# concurrent label writers. git-bug exits 0 if the label is already present.
with_gitbug_lock git bug bug label new "$BUG_ID" "priority:$PRIORITY" ||
    die "failed to add label 'priority:$PRIORITY' to bug '$BUG_ID'"

printf 'priority:set bug=%s priority=%s\n' "$BUG_ID" "$PRIORITY"
