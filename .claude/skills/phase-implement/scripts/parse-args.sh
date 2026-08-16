#!/usr/bin/env bash
# when: you need to split a phase-implement invocation argument into PLAN and PHASE identifiers
#   before reading a plan file or invoking phase-implement steps; handles both date-slug and
#   legacy Dewey-decimal plan labels.
# usage: parse-args.sh PLAN-PHASE | PLAN PHASE
#   e.g. parse-args.sh 2026-08-08-session-stats-1  → PLAN=2026-08-08-session-stats PHASE=1
#   e.g. parse-args.sh 2.1-1.2                     → PLAN=2.1 PHASE=1.2
# approved: yes
# Parse plan and phase identifiers from phase-implement arguments.
# Accepts both Dewey-decimal plan labels (legacy) and date-slug plan labels.
#
# Forms accepted:
#   PLAN-PHASE   (single arg, hyphen-separated — last -N or -N.M suffix is PHASE)
#   PLAN PHASE   (two args — PLAN is any label, PHASE is Dewey-decimal)
#
# Examples (Dewey):
#   2-1       → PLAN=2,   PHASE=1
#   2.1-1     → PLAN=2.1, PHASE=1
#   2.1-1.2   → PLAN=2.1, PHASE=1.2
#   2.1 1.2   → PLAN=2.1, PHASE=1.2
#
# Examples (date-slug):
#   2026-08-08-session-stats-1   → PLAN=2026-08-08-session-stats, PHASE=1
#   2026-08-08-session-stats-1.2 → PLAN=2026-08-08-session-stats, PHASE=1.2
#   2026-08-08-session-stats 1   → PLAN=2026-08-08-session-stats, PHASE=1
#
# Prints:  PLAN=...  then  PHASE=...
# Exits 0 on success, 1 on parse failure.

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
DEWEY='^[0-9]+(\.[0-9]+)*$'

usage() {
    echo "Usage: parse-args.sh PLAN-PHASE | PLAN PHASE" >&2
    echo "  e.g. parse-args.sh 2-1                          (Dewey plan 2, phase 1)" >&2
    echo "  e.g. parse-args.sh 2.1-1.2                      (Dewey sub-plan 2.1, phase 1.2)" >&2
    echo "  e.g. parse-args.sh 2026-08-08-session-stats-1   (date-slug plan, phase 1)" >&2
    echo "  e.g. parse-args.sh 2026-08-08-session-stats 1   (two-arg form)" >&2
    exit 1
}

if [ $# -eq 1 ]; then
    # PLAN-PHASE — split on the last hyphen followed by a Dewey phase ordinal.
    # Greedy match: everything up to the last -N[.M] is the plan label; the
    # trailing -N[.M] is the phase.  Works for both Dewey and date-slug plans.
    if [[ "$1" =~ ^(.+)-([0-9]+(\.[0-9]+)*)$ ]]; then
        PLAN="${BASH_REMATCH[1]}"
        PHASE="${BASH_REMATCH[2]}"
    else
        echo "Error: could not parse PLAN and PHASE from '$1'" >&2
        echo "  Expected: PLAN-PHASE where PHASE ends in a number (e.g. 2.1-1 or 2026-08-08-my-plan-1)" >&2
        usage
    fi
elif [ $# -eq 2 ]; then
    # Two-arg form: PLAN is any non-empty label; PHASE must be Dewey-decimal.
    if [[ -z "$1" ]]; then
        echo "Error: PLAN argument is empty" >&2
        usage
    fi
    if [[ "$2" =~ $DEWEY ]]; then
        PLAN="$1"
        PHASE="$2"
    else
        echo "Error: PHASE argument '$2' must be a Dewey-decimal number (e.g. 1, 1.2)" >&2
        usage
    fi
else
    echo "Error: expected 1 or 2 arguments, got $#" >&2
    usage
fi

echo "PLAN=${PLAN}"
echo "PHASE=${PHASE}"
