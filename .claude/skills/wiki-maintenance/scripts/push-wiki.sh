#!/opt/homebrew/bin/bash
# Commit and push all wiki changes to the GitHub project wiki.
#
# Canonical location (wiki-maintenance skill):
#   .claude/skills/wiki-maintenance/scripts/push-wiki.sh
#
# Usage (from vault root):
#   .claude/skills/wiki-maintenance/scripts/push-wiki.sh "commit message"
# Or via thin wrapper: ./push-wiki.sh "commit message"
set -euo pipefail

# scripts/ -> wiki-maintenance/ -> skills/ -> .claude/ -> vault root
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)"
cd "$ROOT"

SYNC="$ROOT/.claude/skills/wiki-maintenance/scripts/sync-github-wiki-slugs.sh"

SLUGS="$ROOT/.claude/skills/wiki-maintenance/scripts/obsidian-github-slugs.sh"

# Nested Obsidian paths (Optics/Foo.md) must also exist as root hyphen slugs
# (Optics-Foo.md) so GitHub wiki URLs /wiki/Optics-Foo resolve. Nested = SoT.
# Keep slugs on disk through commit/push; hide afterward for Obsidian.
if [ -f "$SLUGS" ]; then
  bash "$SLUGS" restore
fi
bash "$SYNC" --keep-slugs

MSG="${1:-Wiki update}"
git add -A
if git diff --cached --quiet; then
  echo "Nothing to commit."
  bash "$SLUGS" hide 2>/dev/null || true
  exit 0
fi
git commit -m "$MSG"
git push origin HEAD:master
echo "Pushed to GitHub wiki."
bash "$SLUGS" hide
