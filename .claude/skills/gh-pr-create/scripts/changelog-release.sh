#!/opt/homebrew/bin/bash
# changelog-release.sh — Cut a versioned release section into CHANGELOG.md.
#
# Stamps a `## [<version>] — <date>` marker heading immediately above the existing
# per-phase entries (Option A: version marker over phase detail). The empty
# `## [Unreleased]` section is left in place; the new marker groups every entry beneath
# it — down to the previous version marker — as belonging to this release. The point is
# that the finalized CHANGELOG lands in the PR branch, so the only post-merge step is
# pushing the tag.
#
# Usage:
#   changelog-release.sh <version> [--summary "<one-line summary>"] [--date YYYY-MM-DD]
#
# Arguments:
#   <version>            Release version, e.g. 0.2.14 (derived by the caller).
#   --summary "<text>"   One-line release summary (default: "Release <version>.").
#   --date YYYY-MM-DD    Release date (default: today, `date +%F`).
#
# Behaviour:
#   - Idempotent: if a `## [<version>]` heading already exists, prints a notice and
#     exits 0 without modifying the file.
#   - Inserts the marker before the first entry heading that follows `## [Unreleased]`.
#     If no such entry exists (empty changelog), appends the marker after `[Unreleased]`.
#   - Exits non-zero if CHANGELOG.md or the `## [Unreleased]` heading is missing.

set -euo pipefail

REPO=$(git rev-parse --show-toplevel)
CHANGELOG="$REPO/CHANGELOG.md"

version="${1:-}"
shift || true

if [[ -z "$version" ]]; then
    echo "ERROR: version argument is required (e.g. 0.2.14)." >&2
    exit 2
fi

summary=""
date=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --summary)
            summary="${2:-}"
            shift 2
            ;;
        --date)
            date="${2:-}"
            shift 2
            ;;
        *)
            echo "ERROR: unknown argument '$1'." >&2
            exit 2
            ;;
    esac
done

[[ -n "$summary" ]] || summary="Release ${version}."
[[ -n "$date" ]] || date=$(date +%F)

if [[ ! -f "$CHANGELOG" ]]; then
    echo "ERROR: $CHANGELOG not found." >&2
    exit 1
fi

if ! grep -q '^## \[Unreleased\]' "$CHANGELOG"; then
    echo "ERROR: no '## [Unreleased]' heading in $CHANGELOG." >&2
    exit 1
fi

if grep -q "^## \[${version}\]" "$CHANGELOG"; then
    echo "Notice: '## [${version}]' already present in CHANGELOG.md — nothing to do."
    exit 0
fi

tmp=$(mktemp)
# Insert the release block before the first entry heading that appears AFTER the
# `## [Unreleased]` line. Track state with awk: `seen_unreleased` flips on that heading,
# `done` guards against inserting more than once.
awk -v version="$version" -v date="$date" -v summary="$summary" '
    BEGIN { seen_unreleased = 0; done = 0 }
    {
        if (!done && seen_unreleased && $0 ~ /^## \[/) {
            printf "## [%s] — %s\n\n%s\n\n---\n\n", version, date, summary
            done = 1
        }
        if ($0 ~ /^## \[Unreleased\]/) { seen_unreleased = 1 }
        print
    }
    END {
        if (!done) {
            printf "\n## [%s] — %s\n\n%s\n\n---\n", version, date, summary
        }
    }
' "$CHANGELOG" > "$tmp"

mv "$tmp" "$CHANGELOG"
echo "Cut release section '## [${version}] — ${date}' into CHANGELOG.md."
