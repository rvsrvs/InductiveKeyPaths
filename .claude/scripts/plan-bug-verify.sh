#!/opt/homebrew/bin/bash
# when: you must assert plan-tracking store-health invariants (landed ⇒ closed) over the git-bug
#   store after import/back-fill/land, rather than hand-scanning open plan-bugs for landed: labels.
# usage: plan-bug-verify.sh landed-implies-closed
# approved: yes
# plan-bug-verify.sh — assert plan-tracking store-health invariants over the
# git-bug store (Plan 2026-07-30-plan-tracking-store-health-and-shell-safety-
# hardening, Phase 1; bug 8001ee5, Decision Log D1/D6).
#
# The one invariant this phase adds:
#
#   landed ⇒ closed — every kind:plan bug carrying a `landed:<X.Y.Z>` label MUST
#   be `closed`. A landed-but-open plan is the exact defect 8001ee5 tracks: a
#   finished plan that still pollutes every "what's outstanding" query. The
#   back-fill (plan-bug-backfill-close.sh) and the hardened cmd_land close
#   establish the invariant; this script asserts it, and its bats pins both the
#   pass (after back-fill) and the fail (a seeded landed-but-open bug).
#
# Enumeration is a DIRECT ref scan (`git for-each-ref refs/bugs/*`), not the
# bleve-indexed `git bug ls` — the index is stale/incomplete on git-bug 0.10.1
# (bug aaf8251); per-ref `git bug bug show` is reliable. Phase 2 factors this scan
# into plan-bug-enumerate.sh and this script switches to it. Every read serializes
# on the shared store lock (with_store_lock, D1).
#
# Usage
# -----
#   plan-bug-verify.sh landed-implies-closed
#       → exit 0 if the invariant holds; else print each `VIOLATION=<id>` and exit 1.
#
# Exit: 0 if the invariant holds; 1 on a violation, bad arguments, or git-bug absence.

set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

die() {
    echo "Error: $1" >&2
    exit 1
}

# shellcheck source-path=SCRIPTDIR source=lib/gitbug-store-lock.sh
# shellcheck disable=SC1091  # sourced helper is followed under -x; plain gate cannot open it
source "$DIR/lib/gitbug-store-lock.sh"

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# _read_bug_json <id> — the bug's json, or empty on a read failure. Direct git-bug
# read; only ever called through with_store_lock (D1).
_read_bug_json() {
    git bug bug show "$1" --format json 2>/dev/null || true
}

# cmd_landed_implies_closed — assert every landed kind:plan bug is closed. Prints
# `VIOLATION=<id>` per offender; exits 1 if any, else 0.
cmd_landed_implies_closed() {
    gitbug_available || die "git-bug not available — cannot verify the store"

    local ref id json is_plan landed st violations=0
    while IFS= read -r ref; do
        id="${ref#refs/bugs/}"
        [[ -n "$id" ]] || continue
        json="$(with_store_lock _read_bug_json "$id")"
        [[ -n "$json" ]] || continue
        is_plan="$(printf '%s' "$json" | jq -r '[.labels[]? | select(. == "kind:plan")] | length')"
        [[ "$is_plan" -gt 0 ]] || continue
        landed="$(printf '%s' "$json" | jq -r '[.labels[]? | select(startswith("landed:"))] | length')"
        [[ "$landed" -gt 0 ]] || continue
        st="$(printf '%s' "$json" | jq -r '.status')"
        if [[ "$st" != closed ]]; then
            echo "VIOLATION=${id}"
            violations=$((violations + 1))
        fi
    done < <(git for-each-ref --format='%(refname)' 'refs/bugs/*')

    if [[ "$violations" -gt 0 ]]; then
        echo "# plan-bug-verify: ${violations} landed-but-open kind:plan bug(s) — run plan-bug-backfill-close.sh" >&2
        return 1
    fi
    echo "# plan-bug-verify: landed ⇒ closed holds"
}

main() {
    local sub="${1:-}"
    shift || true
    case "$sub" in
        landed-implies-closed) cmd_landed_implies_closed "$@" ;;
        "" | -h | --help)
            sed -n '2,40p' "$0" | sed 's/^# \{0,1\}//'
            exit 1
            ;;
        *) die "unknown subcommand '$sub' (expected: landed-implies-closed)" ;;
    esac
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
