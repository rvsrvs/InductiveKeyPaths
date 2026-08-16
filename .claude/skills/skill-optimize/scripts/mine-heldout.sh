#!/usr/bin/env bash
# when: you need to regenerate held-out corpus items for a skill from the current test suite;
#   run after the test suite changes to refresh heldout/ with up-to-date input.md/oracle.swift
#   pairs; idempotent — existing items with the same signature are not duplicated.
# usage: mine-heldout.sh <skill>
# approved: no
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
# mine-heldout.sh <skill>
#
# Scans Tests/ and example executable sources for Swift types that match the target
# skill's item shape (Root type + optic usage), extracts input.md / oracle.swift pairs,
# and writes them to corpus/<skill>/heldout/item-<N>/.
#
# Stamps a mining-revision comment in corpus/<skill>/ledger.md noting the git SHA of
# the test suite at mining time.
#
# Idempotent: an existing item whose oracle.swift content is identical to the candidate
# is not duplicated.
#
# Signature matching rules per skill:
#   law-verify  — files containing @Suite + #inductive + #expect
#   route-verify — files containing @Suite + route( or Routes + #expect
#
# For each matched file: the file itself becomes oracle.swift; a generated input.md
# describes the root type and intent extracted from the file's first @Suite annotation.

if [[ $# -ne 1 ]]; then
	printf 'Usage: mine-heldout.sh <skill>\n' >&2
	exit 1
fi

SKILL=$1

if [[ -z "$SKILL" ]]; then
	printf 'mine-heldout.sh: skill must not be empty\n' >&2
	exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CORPUS="${SCRIPT_DIR}/../corpus/$SKILL"

if [[ ! -d "$CORPUS" ]]; then
	printf 'mine-heldout.sh: corpus directory not found: %s\n' "$CORPUS" >&2
	exit 1
fi

HELDOUT_DIR="$CORPUS/heldout"
mkdir -p "$HELDOUT_DIR"

LEDGER="$CORPUS/ledger.md"
if [[ ! -f "$LEDGER" ]]; then
	printf 'mine-heldout.sh: ledger.md not found: %s\n' "$LEDGER" >&2
	exit 1
fi

# Determine the subject repo root (where Tests/ and Sources/ live)
SUBJECT_REPO=$(git rev-parse --show-toplevel)

# Determine the current git SHA for stamping
MINING_SHA=$(git -C "$SUBJECT_REPO" rev-parse HEAD)

# Build the grep pattern for matching source files based on skill
case "$SKILL" in
law-verify)
	PATTERN1='@Suite'
	PATTERN2='#inductive'
	PATTERN3='#expect'
	;;
route-verify)
	PATTERN1='@Suite'
	PATTERN2='route('
	PATTERN3='#expect'
	;;
*)
	# Generic fallback: match @Suite + #expect
	PATTERN1='@Suite'
	PATTERN2='#expect'
	PATTERN3='#expect'
	;;
esac

# Scan Tests/ and Sources/ for Swift files matching the skill's item shape
SEARCH_DIRS=()
if [[ -d "$SUBJECT_REPO/Tests" ]]; then
	SEARCH_DIRS+=("$SUBJECT_REPO/Tests")
fi
if [[ -d "$SUBJECT_REPO/Sources" ]]; then
	SEARCH_DIRS+=("$SUBJECT_REPO/Sources")
fi

if [[ ${#SEARCH_DIRS[@]} -eq 0 ]]; then
	printf 'mine-heldout.sh: no Tests/ or Sources/ directories found under %s\n' "$SUBJECT_REPO" >&2
	exit 1
fi

# Collect candidate Swift files matching pattern1 AND pattern2 AND pattern3
candidate_files=()
while IFS= read -r f; do
	candidate_files+=("$f")
done < <(
	find "${SEARCH_DIRS[@]}" -name '*.swift' -type f | sort | while IFS= read -r sf; do
		if grep -q "$PATTERN1" "$sf" 2>/dev/null &&
			grep -q "$PATTERN2" "$sf" 2>/dev/null &&
			grep -q "$PATTERN3" "$sf" 2>/dev/null; then
			printf '%s\n' "$sf"
		fi
	done
)

if [[ ${#candidate_files[@]} -eq 0 ]]; then
	printf 'mine-heldout.sh: no matching Swift files found for skill %s\n' "$SKILL"
	# Stamp ledger even with no new items (idempotent run still records the revision)
	STAMP="<!-- mining-revision: $MINING_SHA -->"
	if ! grep -qF "$STAMP" "$LEDGER" 2>/dev/null; then
		printf '%s\n' "$STAMP" >>"$LEDGER"
	fi
	exit 0
fi

# Determine the next available item index in heldout/
next_index=1
while IFS= read -r existing_dir; do
	num=$((10#${existing_dir##*-}))
	if [[ $num -ge $next_index ]]; then
		next_index=$((num + 1))
	fi
done < <(find "$HELDOUT_DIR" -maxdepth 1 -mindepth 1 -name 'item-*' -type d 2>/dev/null | sort)

new_count=0

for src_file in "${candidate_files[@]}"; do
	# Extract the suite name from the first @Suite line for input.md title
	suite_name=$(grep -m1 '@Suite' "$src_file" | grep -o '"[^"]*"' | tr -d '"' || true)
	if [[ -z "$suite_name" ]]; then
		suite_name=$(basename "$src_file" .swift)
	fi

	# Compute a signature: the SHA of the oracle candidate content
	candidate_sha=$(shasum -a 256 "$src_file" | cut -d' ' -f1)

	# Check if an existing heldout item already has this content (idempotency)
	already_exists=0
	while IFS= read -r item_dir; do
		existing_oracle="$item_dir/oracle.swift"
		if [[ -f "$existing_oracle" ]]; then
			existing_sha=$(shasum -a 256 "$existing_oracle" | cut -d' ' -f1)
			if [[ "$existing_sha" == "$candidate_sha" ]]; then
				already_exists=1
				break
			fi
		fi
	done < <(find "$HELDOUT_DIR" -maxdepth 1 -mindepth 1 -name 'item-*' -type d 2>/dev/null | sort)

	if [[ $already_exists -eq 1 ]]; then
		continue
	fi

	# Create new item directory
	item_dir="$HELDOUT_DIR/item-$(printf '%02d' "$next_index")"
	mkdir -p "$item_dir"

	# Write oracle.swift: verbatim copy of the source file
	cp "$src_file" "$item_dir/oracle.swift"

	# Generate input.md: describe the root type and intent
	rel_src="${src_file#"$SUBJECT_REPO/"}"
	{
		printf '# %s corpus item-%02d — mined from %s\n\n' "$SKILL" "$next_index" "$rel_src"
		printf '## Source\n\n'
		printf '`%s`\n\n' "$rel_src"
		printf '## Suite\n\n'
		printf '%s\n\n' "$suite_name"
		printf '## Intent\n\n'
		case "$SKILL" in
		law-verify)
			printf 'Verify that the optics emitted by `#inductive` satisfy get/set (or embed/extract) round-trip laws.\n'
			;;
		route-verify)
			printf 'Verify that the route definitions satisfy the correct label-matching contract.\n'
			;;
		*)
			printf 'Verify the oracle assertions in this test suite pass with the candidate SKILL.md applied.\n'
			;;
		esac
		printf '\n## Mining metadata\n\n'
		printf '- Mining revision: `%s`\n' "$MINING_SHA"
		printf '- Mined from: `%s`\n' "$rel_src"
	} >"$item_dir/input.md"

	next_index=$((next_index + 1))
	new_count=$((new_count + 1))
done

# Stamp mining-revision into ledger.md (idempotent: only add if not already present)
STAMP="<!-- mining-revision: $MINING_SHA -->"
if ! grep -qF "$STAMP" "$LEDGER" 2>/dev/null; then
	printf '%s\n' "$STAMP" >>"$LEDGER"
fi

printf 'mine-heldout.sh: %d new item(s) written to %s (mining-revision: %s)\n' \
	"$new_count" "$HELDOUT_DIR" "$MINING_SHA"
