#!/opt/homebrew/bin/bash
# Commit and push all wiki changes to the GitHub project wiki.
#
# Canonical location (wiki-maintenance skill):
#   .claude/skills/wiki-maintenance/scripts/push-wiki.sh
#
# Usage (from vault root):
#   .claude/skills/wiki-maintenance/scripts/push-wiki.sh "commit message"
#   .claude/skills/wiki-maintenance/scripts/push-wiki.sh "commit message" -- path1 path2
#   .claude/skills/wiki-maintenance/scripts/push-wiki.sh --allow-dirty "commit message"
# Or via thin wrapper: ./push-wiki.sh "commit message"
#
# Preflight (bug a20a8a3): by default HALTs when the vault is already dirty so a
# concurrent session's uncommitted work cannot be bundled into this publish. Use
# --allow-dirty to override, or pass `-- path…` for a path-scoped publish (still
# requires those paths to be the intentional set — does not auto-add foreign dirt).
set -euo pipefail

# scripts/ -> wiki-maintenance/ -> skills/ -> .claude/ -> vault root
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)"
cd "$ROOT"

SYNC="$ROOT/.claude/skills/wiki-maintenance/scripts/sync-github-wiki-slugs.sh"
SLUGS="$ROOT/.claude/skills/wiki-maintenance/scripts/obsidian-github-slugs.sh"

ALLOW_DIRTY=0
MSG=""
PATHS=()
parse_paths=0
for arg in "$@"; do
    if [[ $parse_paths -eq 1 ]]; then
        PATHS+=("$arg")
        continue
    fi
    case "$arg" in
        --allow-dirty) ALLOW_DIRTY=1 ;;
        --) parse_paths=1 ;;
        -*)
            echo "Error: unknown option '$arg' (supported: --allow-dirty, -- <paths…>)" >&2
            exit 1
            ;;
        *)
            if [[ -z "$MSG" ]]; then
                MSG="$arg"
            else
                echo "Error: unexpected argument '$arg' (message already set to '$MSG')" >&2
                exit 1
            fi
            ;;
    esac
done
MSG="${MSG:-Wiki update}"

# Dirty preflight — before restore/sync mutate the tree (a20a8a3).
if [[ $ALLOW_DIRTY -eq 0 && ${#PATHS[@]} -eq 0 ]]; then
    if [[ -n "$(git status --porcelain 2>/dev/null || true)" ]]; then
        echo "Error: wiki vault is dirty. Refusing to publish so concurrent-session work is not bundled." >&2
        echo "  Commit/stash foreign work, pass --allow-dirty, or path-scope with: $0 \"msg\" -- path…" >&2
        git status --short >&2 || true
        exit 1
    fi
fi

# Nested Obsidian paths (Optics/Foo.md) must also exist as root hyphen slugs
# (Optics-Foo.md) so GitHub wiki URLs /wiki/Optics-Foo resolve. Nested = SoT.
# Keep slugs on disk through commit/push; hide afterward for Obsidian.
if [[ -f "$SLUGS" ]]; then
    /opt/homebrew/bin/bash "$SLUGS" restore
fi
/opt/homebrew/bin/bash "$SYNC" --keep-slugs

if ((${#PATHS[@]} > 0)); then
    git add -- "${PATHS[@]}"
else
    git add -A
fi
if git diff --cached --quiet; then
    echo "Nothing to commit."
    /opt/homebrew/bin/bash "$SLUGS" hide 2>/dev/null || true
    exit 0
fi
git commit -m "$MSG"
# Wiki remote is origin of this vault (*.wiki.git); block-master-push allows it.
git push origin HEAD:master
echo "Pushed to GitHub wiki."
/opt/homebrew/bin/bash "$SLUGS" hide
