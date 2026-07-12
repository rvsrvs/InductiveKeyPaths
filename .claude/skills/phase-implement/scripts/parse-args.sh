#!/bin/bash
# Parse plan and phase numbers from phase-implement arguments.
# Accepts:  M.N       (e.g. 2.1)
#           M N       (e.g. 2 1)
# Prints two lines:  PLAN=M  then  PHASE=N
# Exits 0 on success, 1 on parse failure.

usage() {
    echo "Usage: parse-args.sh M.N | M N" >&2
    echo "  e.g. parse-args.sh 2.1" >&2
    echo "  e.g. parse-args.sh 2 1" >&2
    exit 1
}

if [ $# -eq 1 ]; then
    # Expect M.N dot notation
    if [[ "$1" =~ ^([0-9]+)\.([0-9]+)$ ]]; then
        PLAN="${BASH_REMATCH[1]}"
        PHASE="${BASH_REMATCH[2]}"
    else
        echo "Error: single argument must be in M.N format (e.g. 2.1)" >&2
        usage
    fi
elif [ $# -eq 2 ]; then
    # Expect M N space notation
    if [[ "$1" =~ ^[0-9]+$ ]] && [[ "$2" =~ ^[0-9]+$ ]]; then
        PLAN="$1"
        PHASE="$2"
    else
        echo "Error: both arguments must be integers (e.g. 2 1)" >&2
        usage
    fi
else
    echo "Error: expected 1 or 2 arguments, got $#" >&2
    usage
fi

echo "PLAN=${PLAN}"
echo "PHASE=${PHASE}"
