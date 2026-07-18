#!/bin/bash
# Parse plan identifier and description from plan-create arguments.
# Plan number is a Dewey-decimal number; description is a quoted string.
#
# Accepts:  PLAN "description"   (two arguments)
#           PLAN                 (plan number only; description must be asked)
#
# Plan number examples:
#   2       → PLAN=2   VERSION=0.2.0  FILE=plans/Plan2.md
#   2.1     → PLAN=2.1 VERSION=0.2.1  FILE=plans/Plan2.1.md
#   2.2     → PLAN=2.2 VERSION=0.2.2  FILE=plans/Plan2.2.md
#   4a      → PLAN=4a  VERSION=0.4.1  FILE=plans/Plan4a.md   (letter suffix: patch .1)
#   4b      → PLAN=4b  VERSION=0.4.2  FILE=plans/Plan4b.md   (letter suffix: patch .2)
#
# Versioning rule:
#   N       → 0.N.0
#   N.M     → 0.N.M
#   Na      → 0.N.1  (a=1, b=2, ...)
#
# Prints:  PLAN=...  VERSION=...  PLAN_DIR=plans  FILE=plans/Plan<N>.md  DESCRIPTION=...
# Exits 0 on success, 1 on parse failure.

DEWEY_INT='^[0-9]+$'
DEWEY_DEC='^([0-9]+)\.([0-9]+)$'
DEWEY_LET='^([0-9]+)([a-z])$'

usage() {
    echo "Usage: parse-args.sh PLAN [\"description\"]" >&2
    echo "  e.g. parse-args.sh 3 \"Add traversals\"" >&2
    echo "  e.g. parse-args.sh 2.2 \"Interpolated sub-plan\"" >&2
    echo "  e.g. parse-args.sh 4a \"First half of plan 4\"" >&2
    exit 1
}

if [ $# -lt 1 ] || [ $# -gt 2 ]; then
    echo "Error: expected 1 or 2 arguments, got $#" >&2
    usage
fi

PLAN_RAW="$1"
DESCRIPTION="${2:-}"

if [[ "$PLAN_RAW" =~ $DEWEY_INT ]]; then
    PLAN="$PLAN_RAW"
    MINOR="$PLAN_RAW"
    PATCH="0"
elif [[ "$PLAN_RAW" =~ $DEWEY_DEC ]]; then
    PLAN="$PLAN_RAW"
    MINOR="${BASH_REMATCH[1]}"
    PATCH="${BASH_REMATCH[2]}"
elif [[ "$PLAN_RAW" =~ $DEWEY_LET ]]; then
    PLAN="$PLAN_RAW"
    MINOR="${BASH_REMATCH[1]}"
    LETTER="${BASH_REMATCH[2]}"
    PATCH=$(( $(printf '%d' "'$LETTER") - 96 ))  # a=1, b=2, ...
else
    echo "Error: plan number must be an integer (3), decimal (2.2), or letter-suffix (4a)" >&2
    usage
fi

VERSION="0.${MINOR}.${PATCH}"
PLAN_DIR="plans"
FILE="${PLAN_DIR}/Plan${PLAN}.md"

echo "PLAN=${PLAN}"
echo "VERSION=${VERSION}"
echo "PLAN_DIR=${PLAN_DIR}"
echo "FILE=${FILE}"
echo "DESCRIPTION=${DESCRIPTION}"
