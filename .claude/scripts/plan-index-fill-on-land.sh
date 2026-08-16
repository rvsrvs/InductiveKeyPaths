#!/usr/bin/env bash
# when: you explicitly want a human catalog row in plans/INDEX.md after a tagged land (opt-in;
#   not the default land path) — fill exactly that plan's row (never whole-file regen) and open
#   an index-fill/* correction PR. Default land skips this; version truth is Landed: + tag + git-bug.
# usage: plan-index-fill-on-land.sh --plan <label> --version <X.Y.Z> [--repo-url <url>] [--title <t>] [--no-network] [--base <ref>]
# portability: any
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
# plan-index-fill-on-land.sh — post-merge INDEX fill + correction PR (D6/D7).
#
# Plan 2026-07-30-index-master-only-land-fill Phase 4. Feature branches never
# stage plans/INDEX.md; after the maintainer squash-merges and the bot tags the
# release, this script:
#
#   1. Ensures a row exists for the plan (insert pending via plan-index add if
#      missing — only here, never on feature branches).
#   2. Fills exactly that row via plan-index set-row (D7; never whole-file regen).
#   3. If INDEX differs from origin/master: commits ONLY plans/INDEX.md on
#      index-fill/<plan>-<version>, pushes the branch, opens a correction PR.
#      Never pushes master.
#
# Invoked from plan-tag-on-merge.sh after a successful tag. Failures are warnings
# only — the tag is already pushed; this script never untags.
#
# Usage:
#   plan-index-fill-on-land.sh --plan <label> --version <X.Y.Z> [options]
#
#   --plan <label>         Plan label (date-slug or Dewey). REQUIRED.
#   --version <X.Y.Z>      Landed version (tag basename). REQUIRED.
#   --repo-url <url>       Releases URL base (default:
#                          https://github.com/rvsrvs/InductiveKeyPaths/releases/tag).
#   --title <text>         INDEX title cell if the plan file has no H1 (optional).
#   --no-network           Skip push + gh pr create (local edit + branch only;
#                          bats / offline). Still commits on the index-fill branch
#                          when INDEX is dirty vs origin/master.
#   --base <commit-ish>    Base for the index-fill branch (default: origin/master,
#                          then master, then HEAD).
#
# Output (machine-readable, on stdout):
#   PLAN_LABEL=<label>
#   VERSION=<X.Y.Z>
#   INDEX_FILL=noop|updated|branched
#   INDEX_FILL_BRANCH=<name>     (when branched)
#   INDEX_FILL_PR=<url|skipped|failed>  (when branched + network)
#   STATUS=ok|warn
#
# Exit codes:
#   0  — fill applied or already current (network failures still exit 0 with
#        STATUS=warn so the land path never fails the tag).
#   1  — bad arguments or unrecoverable local fill error.

REPO="$(git rev-parse --show-toplevel)"
# Tool paths come from this script's install tree (not $REPO): hermetic bats
# check out origin/master for the index-fill branch, and uncommitted .claude
# symlinks in the fixture would otherwise vanish mid-run.
_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPTS="$_SCRIPT_DIR"
PLAN_INDEX="$_SCRIPT_DIR/../skills/plan-archive/scripts/plan-index.sh"
INDEX="$REPO/plans/INDEX.md"
DEFAULT_REPO_URL="https://github.com/rvsrvs/InductiveKeyPaths/releases/tag"

usage() {
    echo "Usage: plan-index-fill-on-land.sh --plan <label> --version <X.Y.Z> [--repo-url <url>] [--title <t>] [--no-network] [--base <ref>]" >&2
    exit 1
}

PLAN=""
VERSION=""
REPO_URL="$DEFAULT_REPO_URL"
TITLE_OVERRIDE=""
NO_NETWORK=false
BASE=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --plan)
            PLAN="${2:-}"
            shift 2
            ;;
        --version)
            VERSION="${2:-}"
            shift 2
            ;;
        --repo-url)
            REPO_URL="${2:-}"
            shift 2
            ;;
        --title)
            TITLE_OVERRIDE="${2:-}"
            shift 2
            ;;
        --no-network)
            NO_NETWORK=true
            shift
            ;;
        --base)
            BASE="${2:-}"
            shift 2
            ;;
        *)
            echo "Error: unknown argument '$1'" >&2
            usage
            ;;
    esac
done

[[ -n "$PLAN" ]] || {
    echo "Error: --plan <label> is required" >&2
    usage
}
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || {
    echo "Error: --version must be X.Y.Z, got '${VERSION}'" >&2
    usage
}

resolve="$(/opt/homebrew/bin/bash "$SCRIPTS/plan-resolve.sh" "$PLAN" 2>/dev/null)" || {
    echo "Error: could not resolve plan label '$PLAN'" >&2
    exit 1
}
plan_file_name="$(sed -n 's/^PLAN_FILE=//p' <<<"$resolve")"
PLAN_FILE="$REPO/plans/$plan_file_name"

# Title for a newly inserted pending row: override > H1 > plan label.
plan_title() {
    if [[ -n "$TITLE_OVERRIDE" ]]; then
        printf '%s\n' "$TITLE_OVERRIDE"
        return 0
    fi
    if [[ -f "$PLAN_FILE" ]]; then
        local h1
        h1="$(grep -m1 -E '^# ' "$PLAN_FILE" | sed 's/^# //' || true)"
        if [[ -n "$h1" ]]; then
            printf '%s\n' "$h1"
            return 0
        fi
    fi
    printf '%s\n' "$PLAN"
}

# Release kind for plan-index add (pending row only). Prefer plan header.
plan_release() {
    if [[ -f "$PLAN_FILE" ]]; then
        local r
        r="$(
            grep -oiE '^>[[:space:]]*\*\*Release:\*\*[[:space:]]*(major|minor|patch)' "$PLAN_FILE" |
                grep -oiE '(major|minor|patch)$' |
                head -1 |
                tr '[:upper:]' '[:lower:]' || true
        )"
        case "$r" in
            major | minor | patch)
                printf '%s\n' "$r"
                return 0
                ;;
        esac
    fi
    printf 'patch\n'
}

if [[ "$PLAN" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9-]+$ ]]; then
    INDEX_LINK="[${PLAN}](${PLAN}.md)"
else
    INDEX_LINK="[${PLAN}](Plan${PLAN}.md)"
fi

tag_url="${REPO_URL}/${VERSION}"

# --- ensure INDEX + pending row, then set-row (always additive) -----------------
/opt/homebrew/bin/bash "$PLAN_INDEX" init >/dev/null
if ! grep -qF "$INDEX_LINK" "$INDEX" 2>/dev/null; then
    title="$(plan_title)"
    release="$(plan_release)"
    /opt/homebrew/bin/bash "$PLAN_INDEX" add "$PLAN" "$title" --release "$release" >/dev/null || {
        echo "Error: plan-index add failed for '$PLAN'" >&2
        exit 1
    }
fi
/opt/homebrew/bin/bash "$PLAN_INDEX" set-row "$PLAN" "$tag_url" >/dev/null || {
    echo "Error: plan-index set-row failed for '$PLAN' → $tag_url" >&2
    exit 1
}

echo "PLAN_LABEL=${PLAN}"
echo "VERSION=${VERSION}"

# --- if INDEX matches origin/master already, nothing to ship --------------------
resolve_base() {
    if [[ -n "$BASE" ]]; then
        printf '%s\n' "$BASE"
        return 0
    fi
    if git -C "$REPO" rev-parse --verify --quiet origin/master >/dev/null 2>&1; then
        printf 'origin/master\n'
        return 0
    fi
    if git -C "$REPO" rev-parse --verify --quiet master >/dev/null 2>&1; then
        printf 'master\n'
        return 0
    fi
    printf 'HEAD\n'
}

base_ref="$(resolve_base)"
base_index_blob=""
if git -C "$REPO" cat-file -e "${base_ref}:plans/INDEX.md" 2>/dev/null; then
    base_index_blob="$(git -C "$REPO" show "${base_ref}:plans/INDEX.md" 2>/dev/null || true)"
fi

if [[ -n "$base_index_blob" ]] && [[ "$(cat "$INDEX")" == "$base_index_blob" ]]; then
    echo "INDEX_FILL=noop"
    echo "STATUS=ok"
    exit 0
fi

# INDEX is dirty relative to base — ship via index-fill branch (never master).
# Use a temporary git worktree so the caller's branch/dirty tree is never
# stashed or force-checked-out (worktree-branch locks, bats fixtures, etc.).
fill_branch="index-fill/${PLAN}-${VERSION}"
wt_dir="$(mktemp -d "${TMPDIR:-/tmp}/ikp-index-fill.XXXXXX")"
cleanup_wt() {
    git -C "$REPO" worktree remove --force "$wt_dir" >/dev/null 2>&1 || true
    rm -rf "$wt_dir" 2>/dev/null || true
}
trap cleanup_wt EXIT

if ! git -C "$REPO" worktree add -f -B "$fill_branch" "$wt_dir" "$base_ref" >/dev/null 2>&1; then
    echo "Warning: could not create worktree for index-fill base '$base_ref'; leaving local INDEX updated only." >&2
    echo "INDEX_FILL=updated"
    echo "STATUS=warn"
    exit 0
fi

# Re-apply ensure+set-row inside the worktree (clean base; pure INDEX delta).
(
    cd "$wt_dir" || exit 1
    /opt/homebrew/bin/bash "$PLAN_INDEX" init >/dev/null
    if ! grep -qF "$INDEX_LINK" plans/INDEX.md 2>/dev/null; then
        title="$(plan_title)"
        release="$(plan_release)"
        /opt/homebrew/bin/bash "$PLAN_INDEX" add "$PLAN" "$title" --release "$release" >/dev/null
    fi
    /opt/homebrew/bin/bash "$PLAN_INDEX" set-row "$PLAN" "$tag_url" >/dev/null
    git add -- plans/INDEX.md
    if git diff --cached --quiet; then
        exit 2
    fi
    git commit -q -m "plans/INDEX.md: fill ${PLAN} → ${VERSION} (post-merge index-fill)"
)
wt_rc=$?
if [[ "$wt_rc" -eq 2 ]]; then
    echo "INDEX_FILL=noop"
    echo "STATUS=ok"
    exit 0
fi
if [[ "$wt_rc" -ne 0 ]]; then
    echo "Warning: index-fill worktree commit failed; local INDEX was still updated." >&2
    echo "INDEX_FILL=updated"
    echo "STATUS=warn"
    exit 0
fi

echo "INDEX_FILL=branched"
echo "INDEX_FILL_BRANCH=${fill_branch}"

if $NO_NETWORK; then
    echo "INDEX_FILL_PR=skipped"
    echo "STATUS=ok"
    echo "Recovery: git push -u origin ${fill_branch} && gh pr create --base master --head ${fill_branch} --title \"INDEX fill: ${PLAN} → ${VERSION}\" --body \"Post-merge index-fill for Plan ${PLAN} (${VERSION}). Never push master.\"" >&2
    exit 0
fi

# Push branch + open correction PR (never master).
if ! git -C "$REPO" push -u origin "$fill_branch" >/dev/null 2>&1; then
    echo "Warning: failed to push ${fill_branch}; tag is already live. Push and open a PR manually." >&2
    echo "INDEX_FILL_PR=failed"
    echo "STATUS=warn"
    echo "Recovery: git push -u origin ${fill_branch} && gh pr create --base master --head ${fill_branch} --title \"INDEX fill: ${PLAN} → ${VERSION}\" --body \"Post-merge index-fill for Plan ${PLAN} (${VERSION}).\"" >&2
    exit 0
fi

pr_url=""
if pr_url="$(
    gh pr create --base master --head "$fill_branch" \
        --title "INDEX fill: ${PLAN} → ${VERSION}" \
        --body "Post-merge index-fill for Plan \`${PLAN}\` at \`${VERSION}\`.

Feature branches do not stage \`plans/INDEX.md\`; this correction PR transports the single-row fill to master (Plan 2026-07-30-index-master-only-land-fill D6/D7).

Bot never pushes \`master\`." 2>/dev/null
)"; then
    echo "INDEX_FILL_PR=${pr_url}"
    echo "STATUS=ok"
else
    echo "Warning: gh pr create failed for ${fill_branch}; branch is pushed." >&2
    echo "INDEX_FILL_PR=failed"
    echo "STATUS=warn"
    echo "Recovery: gh pr create --base master --head ${fill_branch} --title \"INDEX fill: ${PLAN} → ${VERSION}\"" >&2
fi
exit 0
