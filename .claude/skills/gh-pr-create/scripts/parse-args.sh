#!/opt/homebrew/bin/bash
# when: /gh-pr-create is invoked and you need to parse --tag major|minor|patch
# usage: parse-args.sh [--tag major|minor|patch] [--current X.Y.Z]
# approved: no
set -euo pipefail
# Parse gh-pr-create flags. --tag declares an ad-hoc release bump; omitted means
# no tag. --current is forwarded to next-version.sh (tests).

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Sibling first (Bucket 3). Then subject-repo fallback so Grok / user-scope
# copies still find next-version.sh when gh-pr-merge lives under the project.
if [[ -z "${NEXT_VERSION:-}" ]]; then
    NEXT_VERSION="${SCRIPT_DIR}/../../gh-pr-merge/scripts/next-version.sh"
    if [[ ! -f "$NEXT_VERSION" ]]; then
        _root="$(git rev-parse --show-toplevel 2>/dev/null || true)"
        if [[ -n "$_root" && -f "$_root/.claude/skills/gh-pr-merge/scripts/next-version.sh" ]]; then
            NEXT_VERSION="$_root/.claude/skills/gh-pr-merge/scripts/next-version.sh"
        fi
    fi
fi

usage() {
    cat <<'EOF'
Usage: parse-args.sh [--tag major|minor|patch] [--current X.Y.Z]

Emit KEY=value:
  TAG_KIND=none|major|minor|patch
  PROSPECTIVE_VERSION=            # empty when TAG_KIND=none
  PROSPECTIVE_VERSION=X.Y.Z       # when --tag is set
EOF
}

TAG_KIND="none"
CURRENT=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --help | -h)
            usage
            exit 0
            ;;
        --tag)
            TAG_KIND="${2:-}"
            if [[ -z "$TAG_KIND" ]]; then
                echo "ERROR: --tag requires major|minor|patch" >&2
                usage >&2
                exit 2
            fi
            shift 2
            ;;
        --current)
            CURRENT="${2:-}"
            if [[ -z "$CURRENT" ]]; then
                echo "ERROR: --current requires X.Y.Z" >&2
                usage >&2
                exit 2
            fi
            shift 2
            ;;
        --*)
            echo "ERROR: unknown option $1" >&2
            usage >&2
            exit 2
            ;;
        *)
            echo "ERROR: unexpected argument $1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

case "$TAG_KIND" in
    none | major | minor | patch) ;;
    *)
        echo "ERROR: --tag must be major|minor|patch (got '$TAG_KIND')" >&2
        exit 2
        ;;
esac

PROSPECTIVE_VERSION=""
if [[ "$TAG_KIND" != "none" ]]; then
    if [[ ! -f "$NEXT_VERSION" ]]; then
        echo "ERROR: next-version.sh not found at $NEXT_VERSION" >&2
        echo "gh-pr-create --tag requires sibling skill gh-pr-merge (co-located)." >&2
        exit 1
    fi
    nv_args=(--bump "$TAG_KIND")
    if [[ -n "$CURRENT" ]]; then
        nv_args+=(--current "$CURRENT")
    fi
    nv_out="$(/opt/homebrew/bin/bash "$NEXT_VERSION" "${nv_args[@]}")"
    PROSPECTIVE_VERSION="${nv_out#VERSION_TAG=}"
    if [[ ! "$PROSPECTIVE_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        echo "ERROR: next-version.sh did not emit VERSION_TAG=X.Y.Z (got '$nv_out')" >&2
        exit 1
    fi
fi

echo "TAG_KIND=${TAG_KIND}"
echo "PROSPECTIVE_VERSION=${PROSPECTIVE_VERSION}"
