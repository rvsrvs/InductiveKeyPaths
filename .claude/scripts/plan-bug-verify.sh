#!/usr/bin/env bash
# when: verifying git-bug store health — asserts that every landed kind:plan bug is closed
#   (the `landed ⇒ closed` invariant established by plan-bug-backfill-close.sh).
# usage: plan-bug-verify.sh landed-implies-closed|tool|snapshot|lock|leftover-open
# portability: any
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
# Enumeration uses the shared snapshot (gitbug_snapshot_all — one bulk read via
# git bug bug --format json, ~90ms for the whole store). The former per-ref approach
# called git bug bug show once per bug (~165ms each) and took ~27s total.
#
# Usage
# -----
#   plan-bug-verify.sh landed-implies-closed
#       → exit 0 if the invariant holds; else print each `VIOLATION=<id>` and exit 1.
#
# Exit: 0 if the invariant holds; 1 on a violation, bad arguments, or git-bug absence.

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

die() {
    echo "Error: $1" >&2
    exit 1
}

# shellcheck disable=SC1091  # sourced helper is followed under -x; plain gate cannot open it
source "${HARNESS_LIB_GITBUG_SNAPSHOT:=$(harness exec --path lib/gitbug-snapshot.sh)}"
export HARNESS_LIB_GITBUG_SNAPSHOT

gitbug_available() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# cmd_landed_implies_closed — assert every landed kind:plan bug is closed. Prints
# `VIOLATION=<id>` per offender; exits 1 if any, else 0.
cmd_landed_implies_closed() {
    gitbug_available || die "git-bug not available — cannot verify the store"

    local all_json
    all_json="$(gitbug_snapshot_all)" || { die "cannot read git-bug snapshot"; }
    [[ -n "$all_json" ]] || { echo "# plan-bug-verify: empty store"; return 0; }

    local violation_lines violations=0
    violation_lines="$(printf '%s' "$all_json" | jq -r '
        .[] |
        select(any(.labels[]?; . == "kind:plan")) |
        select(any(.labels[]?; startswith("landed:"))) |
        select(.status != "closed") |
        "VIOLATION=" + .id
    ')" || true

    if [[ -n "$violation_lines" ]]; then
        printf '%s\n' "$violation_lines"
        violations=$(printf '%s\n' "$violation_lines" | wc -l | tr -d ' ')
        printf '# plan-bug-verify: %s landed-but-open kind:plan bug(s) — run plan-bug-backfill-close.sh\n' \
            "$violations" >&2
        return 1
    fi
    echo "# plan-bug-verify: landed ⇒ closed holds"
}

cmd_tool() {
    gitbug_available || die "git-bug not available"
    if command -v git-bug >/dev/null 2>&1; then
        git-bug version 2>/dev/null || git bug version
    else
        git bug version
    fi
}

# Both helpers are `core`'s since B7, so presence is a resolution question, not a path test.
cmd_snapshot() {
    harness exec --path lib/gitbug-snapshot.sh >/dev/null 2>&1 || die "snapshot helper missing"
    echo "# plan-bug-verify: snapshot helper readable"
}

cmd_lock() {
    harness exec --path lib/gitbug-store-lock.sh >/dev/null 2>&1 || die "lock helper missing"
    echo "# plan-bug-verify: lock helper sourceable"
}

cmd_leftover_open() {
    local sf="${GITBUG_SNAPSHOT_FILE:-}"
    [[ -n "$sf" && -f "$sf" ]] || die "leftover-open requires GITBUG_SNAPSHOT_FILE fixture"
    local hits
    hits="$(jq -r '
        .[]
        | select(any(.labels[]?; . == "kind:plan"))
        | select(.status == "open")
        | select(any(.labels[]?; . == "merged" or startswith("landed:")))
        | "VIOLATION=" + .id
    ' "$sf")" || die "cannot parse leftover-open fixture"
    if [[ -n "$hits" ]]; then
        printf '%s\n' "$hits"
        return 1
    fi
    echo "# plan-bug-verify: no leftover-open kind:plan"
}

main() {
    local sub="${1:-}"
    shift || true
    case "$sub" in
        landed-implies-closed) cmd_landed_implies_closed "$@" ;;
        tool) cmd_tool "$@" ;;
        snapshot) cmd_snapshot "$@" ;;
        lock) cmd_lock "$@" ;;
        leftover-open) cmd_leftover_open "$@" ;;
        "" | -h | --help)
            sed -n '2,40p' "$0" | sed 's/^# \{0,1\}//'
            exit 1
            ;;
        *) die "unknown subcommand '$sub' (expected: landed-implies-closed|tool|snapshot|lock|leftover-open)" ;;
    esac
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
