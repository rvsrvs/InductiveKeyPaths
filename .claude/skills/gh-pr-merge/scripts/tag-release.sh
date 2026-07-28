#!/opt/homebrew/bin/bash
set -euo pipefail
# tag-release.sh — compute the next version from a bump kind, tag HEAD, push to origin,
# retrying if another plan-final merge grabbed the version first.
# Usage: tag-release.sh --bump major|minor|patch --message "MSG" [--max-retries N]
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUMP=""
MSG=""
RETRIES=5
while [[ $# -gt 0 ]]; do
    case "$1" in
        --bump)
            BUMP="${2:-}"
            shift 2
            ;;
        --message)
            MSG="${2:-}"
            shift 2
            ;;
        --max-retries)
            RETRIES="${2:-}"
            shift 2
            ;;
        *)
            echo "Error: unknown argument '$1'" >&2
            exit 1
            ;;
    esac
done
[[ -n "$BUMP" && -n "$MSG" ]] || {
    echo "Error: --bump and --message required" >&2
    exit 1
}

attempt=0
while ((attempt < RETRIES)); do
    attempt=$((attempt + 1))
    # Capture separately so a next-version.sh failure surfaces here, not later as an
    # opaque `set -u` unbound-$VERSION_TAG error (eval hides a failing command sub).
    NV_OUT="$(bash "$DIR/next-version.sh" --bump "$BUMP")" || {
        echo "Error: next-version.sh failed" >&2
        exit 1
    }
    eval "$NV_OUT" # sets VERSION_TAG
    git tag -a "$VERSION_TAG" -m "$MSG"
    if git push origin "$VERSION_TAG" 2>/dev/null; then
        echo "TAGGED=$VERSION_TAG"
        exit 0
    fi
    git tag -d "$VERSION_TAG" >/dev/null 2>&1 || true # collision — recompute & retry
    git fetch --tags --quiet 2>/dev/null || true
done
echo "Error: could not push a unique version tag after $RETRIES attempts" >&2
exit 1
