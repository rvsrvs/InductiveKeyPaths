#!/usr/bin/env bash
# when: you need to hide generated GitHub root aliases from Obsidian File Explorer, or
#   restore them before a slug-sync or publish; called by push-wiki.sh automatically
# usage: obsidian-github-slugs.sh {hide|restore}
# approved: yes
#
# hide    — remove generated root aliases from the working tree and mark
#           skip-worktree (git still tracks them; remote unchanged).
# restore — clear skip-worktree and check out aliases from HEAD (for publish/sync).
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

REPO=$(git rev-parse --show-toplevel) # worktree root (for .claude/ skill-local paths)
# shellcheck source=../../../scripts/lib/wiki-root.sh
source "$REPO/.claude/scripts/lib/wiki-root.sh"
# $WIKI_ROOT — wt/wiki worktree path, correct from any slot worktree context
cd "$WIKI_ROOT"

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
    # mapfile is safe: this script is always invoked as a subprocess (bash-5 shebang);
    # it is never sourced from a zsh session where mapfile is unavailable.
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
