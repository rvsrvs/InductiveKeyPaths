#!/opt/homebrew/bin/bash
# Resolve a Dewey-decimal plan identifier to a plan file name.
# Accepts:  N         (e.g. 2      → Plan2.md)
#           N.M       (e.g. 2.1    → Plan2.1.md)
#           N.M.P     (e.g. 2.1.3  → Plan2.1.3.md)
# Prints two lines:  PLAN=...  then  PLAN_FILE=...
# Exits 0 on success, 1 on parse failure.

usage() {
    echo "Usage: parse-plan-id.sh <plan-id>" >&2
    echo "  e.g. parse-plan-id.sh 2       → PLAN=2,     PLAN_FILE=Plan2.md" >&2
    echo "  e.g. parse-plan-id.sh 2.1     → PLAN=2.1,   PLAN_FILE=Plan2.1.md" >&2
    echo "  e.g. parse-plan-id.sh 2.1.3   → PLAN=2.1.3, PLAN_FILE=Plan2.1.3.md" >&2
    exit 1
}

if [ $# -ne 1 ]; then
    echo "Error: expected exactly 1 argument, got $#" >&2
    usage
fi

if [[ "$1" =~ ^[0-9]+(\.[0-9]+)*$ ]]; then
    PLAN="$1"
    PLAN_FILE="Plan${PLAN}.md"
else
    echo "Error: plan id must be a Dewey-decimal number (e.g. 2, 2.1, 2.1.3)" >&2
    usage
fi

echo "PLAN=${PLAN}"
echo "PLAN_FILE=${PLAN_FILE}"
