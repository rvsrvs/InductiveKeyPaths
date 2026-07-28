#!/opt/homebrew/bin/bash
set -euo pipefail
# Parse plan identifier, description, and release kind from plan-create arguments.
# Plan number is a Dewey-decimal LABEL; description is a quoted string.
#
# Accepts:  PLAN ["description"] [--release major|minor|patch]
#   PLAN         Dewey-decimal plan label (integer 3, decimal 2.2, letter-suffix 4a).
#   description  optional quoted string (must be asked if omitted).
#   --release    optional bump kind; default minor. Validated against major|minor|patch.
#
# Plan number examples (label only — no version is derived here):
#   2       → PLAN=2   FILE=plans/Plan2.md
#   2.1     → PLAN=2.1 FILE=plans/Plan2.1.md
#   4a      → PLAN=4a  FILE=plans/Plan4a.md   (letter suffix retained as a label)
#
# The version is NO LONGER derived from the plan number. Plan IDs are Dewey
# labels; the concrete semver version is computed at land time from the declared
# release kind (see Plan 3.2, D1/D4). This script only records the declared kind.
#
# Prints:  PLAN=...  PLAN_DIR=plans  FILE=plans/Plan<N>.md  RELEASE=<kind>  DESCRIPTION=...
# Exits 0 on success, 1 on parse failure.

DEWEY_INT='^[0-9]+$'
DEWEY_DEC='^([0-9]+)\.([0-9]+)$'
DEWEY_LET='^([0-9]+)([a-z])$'

usage() {
    echo "Usage: parse-args.sh PLAN [\"description\"] [--release major|minor|patch]" >&2
    echo "  e.g. parse-args.sh 3 \"Add traversals\"" >&2
    echo "  e.g. parse-args.sh 2.2 \"Interpolated sub-plan\" --release patch" >&2
    echo "  e.g. parse-args.sh 4a \"First half of plan 4\" --release major" >&2
    exit 1
}

RELEASE="minor"
POSITIONAL=()

while [ $# -gt 0 ]; do
    case "$1" in
        --release)
            RELEASE="${2:-}"
            shift 2
            ;;
        *)
            POSITIONAL+=("$1")
            shift
            ;;
    esac
done

case "$RELEASE" in
    major | minor | patch) ;;
    *)
        echo "Error: --release must be major|minor|patch" >&2
        usage
        ;;
esac

if [ "${#POSITIONAL[@]}" -lt 1 ] || [ "${#POSITIONAL[@]}" -gt 2 ]; then
    echo "Error: expected 1 or 2 positional arguments, got ${#POSITIONAL[@]}" >&2
    usage
fi

PLAN_RAW="${POSITIONAL[0]}"
DESCRIPTION="${POSITIONAL[1]:-}"

if [[ "$PLAN_RAW" =~ $DEWEY_INT ]]; then
    PLAN="$PLAN_RAW"
elif [[ "$PLAN_RAW" =~ $DEWEY_DEC ]]; then
    PLAN="$PLAN_RAW"
elif [[ "$PLAN_RAW" =~ $DEWEY_LET ]]; then
    PLAN="$PLAN_RAW"
else
    echo "Error: plan number must be an integer (3), decimal (2.2), or letter-suffix (4a)" >&2
    usage
fi

PLAN_DIR="plans"
FILE="${PLAN_DIR}/Plan${PLAN}.md"

echo "PLAN=${PLAN}"
echo "PLAN_DIR=${PLAN_DIR}"
echo "FILE=${FILE}"
echo "RELEASE=${RELEASE}"
echo "DESCRIPTION=${DESCRIPTION}"
