#!/opt/homebrew/bin/bash
# Keep generated GitHub root aliases out of the Obsidian File Explorer.
#
# Why: this vault is also the GitHub wiki repo. Nested paths are the Obsidian
# source of truth; root Namespace-Page.md files are generated so /wiki/Namespace-Page
# resolves. Those root files must stay in git for GitHub, but they clutter
# Obsidian's File Explorer. CSS/Excluded-files cannot reliably hide them there.
#
# hide    — remove generated root aliases from the working tree and mark
#           skip-worktree (git still tracks them; remote unchanged).
# restore — clear skip-worktree and check out aliases from HEAD (for publish/sync).
#
# Usage (from vault root):
#   bash .claude/skills/wiki-maintenance/scripts/obsidian-github-slugs.sh hide
#   bash .claude/skills/wiki-maintenance/scripts/obsidian-github-slugs.sh restore
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)"
cd "$ROOT"

# Nested Namespace-Page aliases + Home→index mirror (both clutter Obsidian Explorer)
MARKER_RE='github-wiki-slug-of:|github-wiki-mirror-of:'

list_generated_root_aliases() {
  # Tracked root .md whose first line (or early content) marks a generated slug/mirror.
  git ls-files -z -- '*.md' | while IFS= read -r -d '' f; do
    # root only
    case "$f" in
      */*) continue ;;
    esac
    if head -5 "$f" 2>/dev/null | grep -qE "$MARKER_RE"; then
      printf '%s\n' "$f"
    elif [ ! -e "$f" ]; then
      # Missing from WT but still tracked — check blob in index
      if git show ":$f" 2>/dev/null | head -5 | grep -qE "$MARKER_RE"; then
        printf '%s\n' "$f"
      fi
    fi
  done
}

MODE="${1:-}"
case "$MODE" in
  hide)
    mapfile -t files < <(list_generated_root_aliases)
    if [ "${#files[@]}" -eq 0 ]; then
      echo "No generated root aliases found."
      exit 0
    fi
    n=0
    for f in "${files[@]}"; do
      git update-index --no-skip-worktree -- "$f" 2>/dev/null || true
      rm -f "$f"
      git update-index --skip-worktree -- "$f"
      n=$((n + 1))
    done
    echo "Obsidian: hid $n generated GitHub root aliases (still in git; remote unchanged)."
    echo "File Explorer should only show nested folders after Obsidian reloads the vault."
    ;;
  restore)
    mapfile -t files < <(list_generated_root_aliases)
    # Also pick up any skip-worktree root md from git ls-files -v
    mapfile -t skipped < <(git ls-files -v | awk '/^S / {print substr($0,3)}' | while read -r f; do
      case "$f" in */*) continue ;; esac
      printf '%s\n' "$f"
    done)
    # union
    declare -A seen=()
    all=()
    for f in "${files[@]:-}" "${skipped[@]:-}"; do
      [ -n "${f:-}" ] || continue
      [ -n "${seen[$f]:-}" ] && continue
      seen[$f]=1
      all+=("$f")
    done
    if [ "${#all[@]}" -eq 0 ]; then
      echo "No skip-worktree / generated root aliases to restore."
      exit 0
    fi
    n=0
    for f in "${all[@]}"; do
      git update-index --no-skip-worktree -- "$f" 2>/dev/null || true
      git checkout -q HEAD -- "$f" 2>/dev/null || true
      n=$((n + 1))
    done
    echo "Restored $n root alias paths from git (ready for slug-sync / publish)."
    ;;
  *)
    echo "Usage: $0 {hide|restore}" >&2
    exit 2
    ;;
esac
