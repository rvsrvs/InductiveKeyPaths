#!/opt/homebrew/bin/bash
# when: archive a closed kind:bug entry to the wiki Reference/Bugs/ namespace
# usage: wiki-archive-bug.sh <bug-id>
# approved: yes
set -euo pipefail
#
# Atomic archive sequence: copy → commit → push.
# Push must succeed before any Phase B source deletion.
# Idempotent: re-run skips commit if file already committed, retries push.

REPO=$(git rev-parse --show-toplevel)
# shellcheck source-path=SCRIPTDIR source=lib/wiki-root.sh
# shellcheck disable=SC1091  # sourced helper is followed under -x; plain gate cannot open it
source "$REPO/.claude/scripts/lib/wiki-root.sh"
# shellcheck source-path=SCRIPTDIR source=lib/gitbug-store-lock.sh
# shellcheck disable=SC1091  # sourced helper is followed under -x; plain gate cannot open it
source "$REPO/.claude/scripts/lib/gitbug-store-lock.sh"

BUG_ID="${1:?usage: wiki-archive-bug.sh <bug-id>}"
DEST="$WIKI_ROOT/Reference/Bugs"
mkdir -p "$DEST"

# Derive a stable slug using the canonical short ID (D6)
SLUG=$(with_store_lock git bug bug show "$BUG_ID" --field shortId)
OUTFILE="$DEST/${SLUG}.md"

# Idempotent: skip commit if file already present and committed
if git -C "$WIKI_ROOT" ls-files --error-unmatch "Reference/Bugs/${SLUG}.md" 2>/dev/null; then
    echo "Already archived: $OUTFILE — skipping commit, retrying push"
else
    # Extract fields using --field selectors and JSON for body text
    TITLE=$(with_store_lock git bug bug show "$BUG_ID" --field title)
    STATUS=$(with_store_lock git bug bug show "$BUG_ID" --field status)
    # labels: one per line — join with ', '
    LABELS=$(with_store_lock git bug bug show "$BUG_ID" --field labels | paste -sd ',' - | sed 's/,/, /g')
    CREATED=$(with_store_lock git bug bug show "$BUG_ID" --field createTime)
    AUTHOR=$(with_store_lock git bug bug show "$BUG_ID" --field author)

    # Extract body from first comment via JSON format; jq required
    command -v jq >/dev/null || {
        echo "Error: jq is required (brew install jq)" >&2
        exit 1
    }
    BODY=$(with_store_lock git bug bug show "$BUG_ID" --format json |
        jq -r 'if (.comments | length) > 0 then .comments[0].message else "" end')

    printf '# %s\n\n**ID:** %s\n**Status:** %s\n**Labels:** %s\n**Author:** %s\n**Created:** %s\n\n---\n\n%s\n' \
        "$TITLE" "$SLUG" "$STATUS" "$LABELS" "$AUTHOR" "$CREATED" "$BODY" >"$OUTFILE"

    git -C "$WIKI_ROOT" add "Reference/Bugs/${SLUG}.md"
    git -C "$WIKI_ROOT" commit -m "Archive bug ${SLUG}: ${TITLE}"
fi

git -C "$WIKI_ROOT" push wiki-github wt/wiki:master
