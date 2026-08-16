#!/usr/bin/env bash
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
# next-version.sh — compute the next semver tag from the current max tag + a bump kind.
# Usage: next-version.sh --bump major|minor|patch [--current X.Y.Z]
#   --current  override the detected max tag (deterministic for tests).
# Output (stdout): VERSION_TAG=X.Y.Z   Exit: 0 ok, 1 bad args / bad version.

BUMP=""
CURRENT=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --bump)
            BUMP="${2:-}"
            shift 2
            ;;
        --current)
            CURRENT="${2:-}"
            shift 2
            ;;
        *)
            echo "Error: unknown argument '$1'" >&2
            exit 1
            ;;
    esac
done

case "$BUMP" in
    major | minor | patch) ;;
    *)
        echo "Error: --bump must be major|minor|patch" >&2
        exit 1
        ;;
esac

if [[ -z "$CURRENT" ]]; then
    git fetch --tags --quiet 2>/dev/null || true
    # `|| true`: with no matching tags `grep` exits 1, which under `set -o
    # pipefail` would abort before the 0.0.0 fallback below could run.
    CURRENT="$(git tag | grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -1 || true)"
    [[ -z "$CURRENT" ]] && CURRENT="0.0.0"
fi

[[ "$CURRENT" =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)$ ]] || {
    echo "Error: unparseable current version '$CURRENT'" >&2
    exit 1
}
MAJ="${BASH_REMATCH[1]}"
MIN="${BASH_REMATCH[2]}"
PAT="${BASH_REMATCH[3]}"

case "$BUMP" in
    major)
        MAJ=$((MAJ + 1))
        MIN=0
        PAT=0
        ;;
    minor)
        MIN=$((MIN + 1))
        PAT=0
        ;;
    patch)
        PAT=$((PAT + 1))
        ;;
esac

echo "VERSION_TAG=${MAJ}.${MIN}.${PAT}"
