#!/opt/homebrew/bin/bash
# Parse plan and phase identifiers from phase-implement arguments.
# Both plan and phase are Dewey-decimal numbers separated by a hyphen.
#
# Accepts:  PLAN-PHASE   (single argument, hyphen-separated)
#           PLAN PHASE   (two arguments)
#
# Examples:
#   2-1       → PLAN=2,   PHASE=1
#   2.1-1     → PLAN=2.1, PHASE=1
#   2.1-1.2   → PLAN=2.1, PHASE=1.2
#   2.1 1.2   → PLAN=2.1, PHASE=1.2
#
# Prints:  PLAN=...  then  PHASE=...
# Exits 0 on success, 1 on parse failure.

DEWEY='^[0-9]+(\.[0-9]+)*$'

usage() {
    echo "Usage: parse-args.sh PLAN-PHASE | PLAN PHASE" >&2
    echo "  e.g. parse-args.sh 2-1       (plan 2, phase 1)" >&2
    echo "  e.g. parse-args.sh 2.1-1     (sub-plan 2.1, phase 1)" >&2
    echo "  e.g. parse-args.sh 2.1-1.2   (sub-plan 2.1, phase 1.2)" >&2
    echo "  e.g. parse-args.sh 2.1 1.2   (two-arg form)" >&2
    exit 1
}

if [ $# -eq 1 ]; then
    # PLAN-PHASE — split on hyphen
    if [[ "$1" =~ ^([0-9]+(\.[0-9]+)*)-([0-9]+(\.[0-9]+)*)$ ]]; then
        PLAN="${BASH_REMATCH[1]}"
        PHASE="${BASH_REMATCH[3]}"
    else
        echo "Error: single argument must be PLAN-PHASE (e.g. 2.1-1 or 2-1.2)" >&2
        usage
    fi
elif [ $# -eq 2 ]; then
    if [[ "$1" =~ $DEWEY ]] && [[ "$2" =~ $DEWEY ]]; then
        PLAN="$1"
        PHASE="$2"
    else
        echo "Error: both arguments must be Dewey-decimal numbers (e.g. 2.1 1.2)" >&2
        usage
    fi
else
    echo "Error: expected 1 or 2 arguments, got $#" >&2
    usage
fi

echo "PLAN=${PLAN}"
echo "PHASE=${PHASE}"
