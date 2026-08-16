#!/usr/bin/env bash
# when: archive a closed kind:bug entry to the wiki Reference/Bugs/ namespace
# usage: wiki-archive-bug.sh <bug-id>
# approved: yes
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
    # Single locked JSON read — all fields in one lock cycle (fix 59329ba)
    command -v jq >/dev/null || {
        echo "Error: jq is required (brew install jq)" >&2
        exit 1
    }
    BUG_JSON=$(with_store_lock git bug bug show "$BUG_ID" --format json)
    TITLE=$(printf '%s' "$BUG_JSON" | jq -r '.title')
    STATUS=$(printf '%s' "$BUG_JSON" | jq -r '.status')
    # labels: array → ', '-joined CSV
    LABELS=$(printf '%s' "$BUG_JSON" | jq -r '[.labels[]] | join(", ")')
    CREATED=$(printf '%s' "$BUG_JSON" | jq -r '.createTime')
    AUTHOR=$(printf '%s' "$BUG_JSON" | jq -r '.author.name')
    BODY=$(printf '%s' "$BUG_JSON" | jq -r 'if (.comments | length) > 0 then .comments[0].message else "" end')

    printf '# %s\n\n**ID:** %s\n**Status:** %s\n**Labels:** %s\n**Author:** %s\n**Created:** %s\n\n---\n\n%s\n' \
        "$TITLE" "$SLUG" "$STATUS" "$LABELS" "$AUTHOR" "$CREATED" "$BODY" >"$OUTFILE"

    git -C "$WIKI_ROOT" add "Reference/Bugs/${SLUG}.md"
    git -C "$WIKI_ROOT" commit -m "Archive bug ${SLUG}: ${TITLE}"
fi

git -C "$WIKI_ROOT" push wiki-github wt/wiki:master
