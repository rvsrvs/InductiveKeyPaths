#!/opt/homebrew/bin/bash
# when: a skill (plan-review designConcerns, code-review deferral, etc.) must file a
#   git-bug issue with labels without re-authoring the git bug create/label sequence.
# usage: file-bug.sh -t "title" -m "body" -l design[,kind:bug,...]
# approved: yes
#
# Creates a bug via `git bug bug new`, applies labels (always stamps kind:bug if missing),
# prints: BUG_ID=<short> TITLE=...
#
# Exit 0 success; 1 usage; 2 git-bug failure.

set -euo pipefail

TITLE=""
BODY=""
LABELS=()

usage() {
    echo "Usage: file-bug.sh -t \"title\" -m \"body\" -l label[,label...]" >&2
    echo "  Labels: deferred | design | test-gap | out-of-scope | evolution | plus any extra." >&2
    echo "  kind:bug is always applied." >&2
    exit 1
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -t | --title)
            TITLE="${2:-}"
            shift 2
            ;;
        -m | --body)
            BODY="${2:-}"
            shift 2
            ;;
        -l | --label)
            IFS=',' read -r -a parts <<<"${2:-}"
            for p in "${parts[@]}"; do
                p="${p// /}"
                [[ -n "$p" ]] && LABELS+=("$p")
            done
            shift 2
            ;;
        -h | --help) usage ;;
        *)
            echo "Error: unknown arg: $1" >&2
            usage
            ;;
    esac
done

[[ -n "$TITLE" && -n "$BODY" ]] || usage
if [[ ${#LABELS[@]} -eq 0 ]]; then
    echo "Error: at least one -l label required" >&2
    usage
fi

# Ensure kind:bug
has_kind=0
for p in "${LABELS[@]}"; do
    [[ "$p" == "kind:bug" ]] && has_kind=1
done
if [[ "$has_kind" -eq 0 ]]; then
    LABELS+=("kind:bug")
fi

if ! command -v git >/dev/null 2>&1; then
    echo "Error: git not found" >&2
    exit 2
fi

if ! git bug version >/dev/null 2>&1; then
    echo "Error: git-bug not available" >&2
    exit 2
fi

OUTPUT="$(git bug bug new -t "$TITLE" -m "$BODY")" || {
    echo "Error: git bug bug new failed" >&2
    echo "$OUTPUT" >&2
    exit 2
}
echo "$OUTPUT"

BUG_ID="$(echo "$OUTPUT" | grep -oE '[0-9a-f]{6,}' | head -1 || true)"
if [[ -z "$BUG_ID" ]]; then
    echo "Error: could not parse bug id from: $OUTPUT" >&2
    exit 2
fi

for p in "${LABELS[@]}"; do
    git bug bug label new "$BUG_ID" "$p" || {
        echo "Error: failed to add label $p to $BUG_ID" >&2
        exit 2
    }
done

printf 'BUG_ID=%s\n' "$BUG_ID"
printf 'TITLE=%s\n' "$TITLE"
