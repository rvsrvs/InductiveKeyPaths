#!/usr/bin/env bash
# when: you need to commit and push wiki content changes to the GitHub wiki remote
# usage: push-wiki.sh "commit message" [--allow-dirty] [--dry-run] [-- path…]
# approved: yes
#
# Commit and push all wiki changes to the GitHub project wiki.
#
# Canonical location (wiki-maintenance skill):
#   .claude/skills/wiki-maintenance/scripts/push-wiki.sh
#
# Usage (from vault root):
#   .claude/skills/wiki-maintenance/scripts/push-wiki.sh "commit message"
#   .claude/skills/wiki-maintenance/scripts/push-wiki.sh "commit message" -- path1 path2
#   .claude/skills/wiki-maintenance/scripts/push-wiki.sh --allow-dirty "commit message"
#   .claude/skills/wiki-maintenance/scripts/push-wiki.sh --dry-run
# Or via thin wrapper: ./push-wiki.sh "commit message"
#
# --dry-run: run cross-wiki registered-prefix rewrite in-memory/print plan; no commit/push.
#
# Preflight (bug a20a8a3): by default HALTs when the vault is already dirty so a
# concurrent session's uncommitted work cannot be bundled into this publish. Use
# --allow-dirty to override, or pass `-- path…` for a path-scoped publish.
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

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO=$(git rev-parse --show-toplevel) # worktree root (for .claude/ skill-local paths)
# shellcheck source=../../../../scripts/lib/wiki-root.sh
source "$REPO/.claude/scripts/lib/wiki-root.sh"
# $WIKI_ROOT  — wt/wiki worktree path (main repo root .worktrees/wiki), correct from any context
# $MAIN_ROOT  — main repo root
ROOT="$WIKI_ROOT"
cd "$ROOT"

SYNC="$SCRIPT_DIR/sync-github-wiki-slugs.sh"
SLUGS="$SCRIPT_DIR/obsidian-github-slugs.sh"
# shellcheck source=lib/wiki-slug.sh
source "$SCRIPT_DIR/lib/wiki-slug.sh"

FOREST_CACHE="${MAIN_ROOT}/.claude/wiki-forest/wiki-forest.json"

ALLOW_DIRTY=0
DRY_RUN=0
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
        --dry-run) DRY_RUN=1 ;;
        --) parse_paths=1 ;;
        -*)
            echo "Error: unknown option '$arg' (supported: --allow-dirty, --dry-run, -- <paths…>)" >&2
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

# Rewrite registered-prefix wikilinks using local forest cache.
# [[TypeTheory/Optics/Yoneda]] → [Yoneda](https://github.com/rvsrvs/TypeTheory/wiki/Optics-Yoneda)
rewrite_cross_wiki_links() {
    local file="$1" dry="$2"
    [[ -f "$FOREST_CACHE" ]] || return 0
    command -v jq >/dev/null 2>&1 || return 0
    command -v rg >/dev/null 2>&1 || return 0
    local content new_content
    content="$(cat "$file")"
    new_content="$content"
    local prefixes
    prefixes="$(jq -r 'keys[]' "$FOREST_CACHE")"
    local pref url path slug label md rg_out rg_rc
    while IFS= read -r pref; do
        [[ -n "$pref" ]] || continue
        url="$(jq -r --arg p "$pref" '.[$p].url' "$FOREST_CACHE")"
        [[ "$url" != "null" && -n "$url" ]] || continue
        # Capture rg output separately so we can distinguish exit 1 (no matches)
        # from exit 2+ (rg error — regex failure, permission denied, etc.).
        rg_out=$(printf '%s' "$content" | rg -o '\[\[[A-Za-z]+/[^]]+\]\]' 2>/dev/null) || {
            rg_rc=$?; [[ $rg_rc -eq 1 ]] || { echo "Error: rg failed (exit $rg_rc) reading $file" >&2; return 1; }
        }
        # Match [[Prefix/rest]] optionally with display [[Prefix/rest|label]]
        while IFS= read -r match; do
            [[ -n "$match" ]] || continue
            # strip [[ ]]
            inner="${match#\[\[}"
            inner="${inner%\]\]}"
            if [[ "$inner" == *"|"* ]]; then
                path="${inner%%|*}"
                label="${inner#*|}"
            else
                path="$inner"
                label="${path##*/}"
            fi
            # only this prefix
            [[ "$path" == "$pref/"* ]] || continue
            rest="${path#"${pref}"/}"
            slug="$(wiki_slug_for "$rest")"
            md="[${label}](${url}/${slug})"
            if [[ "$dry" -eq 1 ]]; then
                echo "REWRITE $file: $match → $md"
            fi
            new_content="${new_content//$match/$md}"
        done <<<"$rg_out"
    done <<<"$prefixes"
    if [[ "$dry" -eq 0 && "$new_content" != "$content" ]]; then
        printf '%s' "$new_content" >"$file"
    fi
}

run_rewrite_pass() {
    local dry="$1"
    local f
    if [[ ! -f "$FOREST_CACHE" ]]; then
        if [[ "$dry" -eq 1 ]]; then
            echo "dry-run: no forest cache at $FOREST_CACHE (skip rewrite)"
        fi
        return 0
    fi
    while IFS= read -r -d '' f; do
        rewrite_cross_wiki_links "$f" "$dry"
    done < <(find . -name '*.md' -type f ! -path './.git/*' ! -path './.obsidian/*' -print0)
}

if [[ $DRY_RUN -eq 1 ]]; then
    echo "push-wiki --dry-run (rewrite plan only; no commit/push)"
    run_rewrite_pass 1
    echo "dry-run complete"
    exit 0
fi

# Dirty preflight — before restore/sync mutate the tree (a20a8a3).
if [[ $ALLOW_DIRTY -eq 0 && ${#PATHS[@]} -eq 0 ]]; then
    if [[ -n "$(git status --porcelain 2>/dev/null || true)" ]]; then
        echo "Error: wiki vault is dirty. Refusing to publish so concurrent-session work is not bundled." >&2
        echo "  Commit/stash foreign work, pass --allow-dirty, or path-scope with: $0 \"msg\" -- path…" >&2
        git status --short >&2 || true
        exit 1
    fi
fi

# Cross-wiki rewrite before slug sync
run_rewrite_pass 0

# Fail closed on dangling registered-prefix links when forest cache is present
if [[ -f "$FOREST_CACHE" ]]; then
    lint_scan="${SCRIPT_DIR}/../../wiki-lint/scripts/lint-scan.sh"
    if [[ -x "$lint_scan" ]] || [[ -f "$lint_scan" ]]; then
        if WIKI_FOREST_CACHE="$FOREST_CACHE" /opt/homebrew/bin/bash "$lint_scan" "$ROOT" 2>/dev/null |
            rg -q $'^critical\tcross-wiki-dangling\t'; then
            echo "Error: dangling cross-wiki links (wiki-lint critical cross-wiki-dangling). Fix before publish." >&2
            WIKI_FOREST_CACHE="$FOREST_CACHE" /opt/homebrew/bin/bash "$lint_scan" "$ROOT" 2>/dev/null |
                rg $'^critical\tcross-wiki-dangling\t' >&2 || true
            exit 1
        fi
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
    git add -- .
fi
if git diff --cached --quiet; then
    echo "Nothing to commit."
    /opt/homebrew/bin/bash "$SLUGS" hide 2>/dev/null || true
    exit 0
fi
git commit -m "$MSG"
# Pre-push divergence check (b21302a): fetch and verify HEAD is not behind the remote before
# pushing. Without this, a push to the wiki-github remote could silently overwrite concurrent
# remote commits (e.g. direct GitHub web edits). Fetch failure is fatal: proceeding blind is
# worse than refusing to push.
if ! git fetch wiki-github master --quiet; then
    echo "Error: could not fetch wiki-github/master — refusing to push blind." >&2
    /opt/homebrew/bin/bash "$SLUGS" hide 2>/dev/null || true
    exit 1
fi
behind=$(git rev-list HEAD..wiki-github/master --count 2>/dev/null || echo 0)
if [[ "$behind" -gt 0 ]]; then
    echo "Error: wiki-github/master is $behind commit(s) ahead of HEAD. Rebase before pushing." >&2
    echo "  git fetch wiki-github master && git rebase wiki-github/master" >&2
    /opt/homebrew/bin/bash "$SLUGS" hide 2>/dev/null || true
    exit 1
fi
# Wiki remote is wiki-github (*.wiki.git); block-master-push allows it.
git push wiki-github HEAD:master
echo "Pushed to GitHub wiki."
/opt/homebrew/bin/bash "$SLUGS" hide
