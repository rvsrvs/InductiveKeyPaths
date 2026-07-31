#!/opt/homebrew/bin/bash
# when: wiki-ingest (or a fixture) needs a concrete vault write root for a forest dest
# usage: wiki-forest-resolve-root.sh --dest TypeTheory|Tooling|Brain|IKP|REVIEW
#        wiki-forest-resolve-root.sh --dest DEST [--mkdir-staging]
#        wiki-forest-resolve-root.sh --help
# approved: yes
#
# Resolves a write root for one forest destination (env-only this land).
# Prints KEY=value lines (STATUS, MODE, ROOT) per
# docs/specs/2026-07-31-forest-ingest-contracts.md §4.3 (D6).
#
# Never clones or inits a vault under the package worktree. Does not create
# directories unless --mkdir-staging is passed (staging ROOT only).
set -euo pipefail

usage() {
    cat <<'EOF'
usage: wiki-forest-resolve-root.sh --dest TypeTheory|Tooling|Brain|IKP|REVIEW
       wiki-forest-resolve-root.sh --dest DEST [--mkdir-staging]

Resolve a forest write root (env-only). Prints STATUS/MODE/ROOT KEY=value lines.
Exit 0 on success; exit 2 on usage error.
EOF
}

emit() {
    local status="$1" mode="$2" root="$3"
    printf 'STATUS=%s\n' "$status"
    printf 'MODE=%s\n' "$mode"
    printf 'ROOT=%s\n' "$root"
}

DEST=""
MKDIR_STAGING=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --dest)
            DEST="${2:-}"
            if [[ -z "$DEST" ]]; then
                echo "Error: --dest requires a value" >&2
                usage >&2
                exit 2
            fi
            shift 2
            ;;
        --mkdir-staging)
            MKDIR_STAGING=1
            shift
            ;;
        -h | --help)
            usage
            exit 0
            ;;
        *)
            echo "Error: unknown argument '$1'" >&2
            usage >&2
            exit 2
            ;;
    esac
done

if [[ -z "$DEST" ]]; then
    echo "Error: --dest is required" >&2
    usage >&2
    exit 2
fi

case "$DEST" in
    TypeTheory | Tooling | Brain | IKP | REVIEW) ;;
    *)
        echo "Error: bad --dest '$DEST' (want TypeTheory|Tooling|Brain|IKP|REVIEW)" >&2
        usage >&2
        exit 2
        ;;
esac

if [[ "$DEST" == "REVIEW" ]]; then
    emit "review" "" ""
    exit 0
fi

PKG="$(git rev-parse --show-toplevel)"

# D2 env key: WIKI_ROOT_<DEST>
env_key="WIKI_ROOT_${DEST}"
env_val="${!env_key-}"

if [[ -n "$env_val" && -d "$env_val" ]]; then
    # Resolve to absolute path without requiring trailing slash.
    abs="$(cd "$env_val" && pwd -P)"
    emit "resolved" "live" "$abs"
    exit 0
fi

# IKP only: existing $PKG/wiki (no invent / no create).
if [[ "$DEST" == "IKP" && -d "${PKG}/wiki" ]]; then
    abs="$(cd "${PKG}/wiki" && pwd -P)"
    emit "resolved" "live" "$abs"
    exit 0
fi

# D1: unresolved → staging (any dest including IKP). PKG is already absolute.
staging="${PKG}/.claude/wiki-forest/staging/${DEST}"
if [[ "$MKDIR_STAGING" -eq 1 ]]; then
    mkdir -p "$staging"
fi
if [[ -d "$staging" ]]; then
    staging="$(cd "$staging" && pwd -P)"
fi

emit "unresolved" "staging" "$staging"
exit 0
