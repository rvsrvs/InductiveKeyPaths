#!/usr/bin/env bash
# when: a one-time cleanup — rename any historical plans/Plan<ID>.md file to its date-slug label
#   (dry-run by default; --apply to git-mv). Tags are never touched; reach for this only when
#   migrating legacy Dewey plan filenames.
# usage: retrofit-plan-names.sh [--apply]   (no flag → dry-run report)
# approved: yes
# Retrofit historical Dewey plan file names to date-slug labels (Plan 3.8, Phase 5).
#
# For each `plans/Plan<ID>.md` present on THIS branch, derive a date-slug label
#   <YYYY-MM-DD>-<kebab-title>
# where the date is the creation date of that plan's version tag and the title
# is the plan's H1 with the `Plan <ID>` designator stripped, then kebabed via the
# shared slugify helper in parse-plan-id.sh. The version tag is the legacy binding
# `Plan N → 0.N.0`, `Plan N.M → 0.N.M` (the immutable pre-3.8 scheme).
#
# Immutable non-goal from Plan 3.8:
#   - Tags are never created, moved, or rewritten — only file names change, and
#     each renamed file is stamped `> **Landed:** X.Y.Z` = its EXISTING tag.
#
# Any Plan<ID>.md whose derived version has no matching tag (an unlanded, still
# in-flight plan) is skipped: only landed plans carry a `Landed:` version, so
# only they are retrofitted. The Dewey scheme is now fully retired — no plan
# retains a Dewey name (the former 3.8 boundary was converted to a date-slug),
# so this mapper renames every landed Plan<ID>.md it finds.
#
# Modes:
#   retrofit-plan-names.sh            # dry-run: print the `old → new (version)` map
#   retrofit-plan-names.sh --apply    # perform `git mv` + stamp `Landed:`
#
# Output (dry-run and --apply both print the map to stdout, one line per plan):
#   plans/Plan3.md -> plans/2026-07-26-inductivewritablekeypath-read-write-lenses.md  (0.3.0)
#
# Exit codes: 0 on success, 1 on usage/derivation error.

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

REPO="$(git rev-parse --show-toplevel)"
PARSE_PLAN_ID="$REPO/.claude/scripts/parse-plan-id.sh"

APPLY=false
if [[ "${1:-}" == "--apply" ]]; then
    APPLY=true
    shift
fi
if [ $# -ne 0 ]; then
    echo "Usage: retrofit-plan-names.sh [--apply]" >&2
    exit 1
fi

# plan_version <dewey-id>
# Map a Dewey plan id to its legacy version tag: N → 0.N.0, N.M → 0.N.M.
plan_version() {
    local id="$1"
    if [[ "$id" =~ ^[0-9]+$ ]]; then
        printf '0.%s.0' "$id"
    else
        printf '0.%s' "$id"
    fi
}

# tag_date <version>
# Print the short creation date (YYYY-MM-DD) of the given tag, or empty if the
# tag does not exist. `|| true` keeps the empty result reaching the caller under
# pipefail when the grep in the pipeline matches nothing.
tag_date() {
    local version="$1"
    git -C "$REPO" tag --list "$version" \
        --format='%(creatordate:short)' 2>/dev/null || true
}

# plan_title <file>
# Extract the plan's title from its H1, stripping the `Plan <ID>` designator in
# both historical forms:
#   `# InductiveKeyPath — Plan N: Title`   → Title
#   `# Plan N.M — Title`                   → Title
plan_title() {
    local file="$1" h1
    h1="$(grep -m1 '^# ' "$file")"
    h1="${h1#\# }"
    # Strip a leading "InductiveKeyPath — " project prefix if present.
    h1="${h1#InductiveKeyPath — }"
    # Strip the "Plan <id>" designator with either ": " or " — " separator.
    h1="$(printf '%s' "$h1" | sed -E 's/^Plan [0-9][0-9.a-z]*( — |: )//')"
    printf '%s' "$h1"
}

# stamp_landed <file> <version>
# Write/replace `> **Landed:** <version>` idempotently. A re-run leaves exactly
# one Landed line. Three anchor modes keep the stamp inside a single header
# blockquote (never splitting one, which would trip markdownlint MD028):
#   release    — a `> **Release:**` line exists: print Landed right after it.
#   blockquote — no Release line but a header blockquote (a `>` line before the
#                first `## ` heading) exists: prepend Landed as that blockquote's
#                first line, with no blank between the two `>` lines.
#   h1         — no header blockquote at all: insert Landed as its own blockquote
#                surrounded by blank lines, immediately after the H1.
stamp_landed() {
    local file="$1" version="$2" stamp anchor tmp
    stamp="> **Landed:** ${version}"
    if grep -qE '^>[[:space:]]*\*\*Release:\*\*' "$file"; then
        anchor='release'
    elif awk '/^## / { exit 1 } /^>/ { found = 1; exit 0 } END { exit found ? 0 : 1 }' "$file"; then
        anchor='blockquote'
    else
        anchor='h1'
    fi
    tmp="$(mktemp)"
    awk -v stamp="$stamp" -v anchor="$anchor" '
        /^>[[:space:]]*\*\*Landed:\*\*/ { next }              # drop any existing Landed line
        # blockquote mode: prepend Landed to the first header blockquote line.
        anchor == "blockquote" && !done && /^## / { done = 1 }
        anchor == "blockquote" && !done && /^>/   { print stamp; done = 1; print; next }
        { print }
        anchor == "release" && /^>[[:space:]]*\*\*Release:\*\*/ { print stamp; next }
        anchor == "h1" && !done && /^# / { print ""; print stamp; done = 1 }
    ' "$file" >"$tmp"
    mv "$tmp" "$file"
}

status=0
for file in "$REPO"/plans/Plan*.md; do
    [ -e "$file" ] || continue
    base="$(basename "$file")"

    # Extract the Dewey id from the file stem (Plan<ID>.md). A non-Dewey stem
    # (e.g. PlanBorrowedWitnessUpgrades-DRAFT) does not match and is skipped.
    if [[ ! "$base" =~ ^Plan([0-9][0-9.]*)\.md$ ]]; then
        continue
    fi
    id="${BASH_REMATCH[1]}"

    version="$(plan_version "$id")"
    date="$(tag_date "$version")"
    if [ -z "$date" ]; then
        # No landed tag → unlanded plan (in-flight worktree). Skip: nothing to
        # bind or date against.
        continue
    fi

    title="$(plan_title "$file")"
    slug_title="$(/opt/homebrew/bin/bash "$PARSE_PLAN_ID" --slugify "$title")"
    if [ -z "$slug_title" ]; then
        echo "Error: empty slug title derived from $base" >&2
        status=1
        continue
    fi
    new_base="${date}-${slug_title}.md"

    echo "plans/${base} -> plans/${new_base}  (${version})"

    if [ "$APPLY" = true ]; then
        git -C "$REPO" mv "plans/${base}" "plans/${new_base}"
        stamp_landed "$REPO/plans/${new_base}" "$version"
    fi
done

exit "$status"
