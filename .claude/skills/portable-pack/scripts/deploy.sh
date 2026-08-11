#!/opt/homebrew/bin/bash
# portability: project
# when: you want to copy the portable-pack manifest set from the IKP .claude/ source
#   tree into a target config-dir (user scope or a tmp dir for testing), or to dry-run
#   the plan, or to verify deployed artifacts are in sync with their source.
# usage: deploy.sh [--dry-run|--verify] --config-dir <dir> --source-dir <claude-dir>
#   --commit <sha> --timestamp <iso8601> [--manifest-file <file>]
# approved: yes
# Deploy portable artifacts from the InductiveKeyPath .claude/ source tree into
# user scope (${CLAUDE_CONFIG_DIR:-$HOME/.claude}).
#
# Usage:
#   deploy.sh [--dry-run] [--verify] \
#             --config-dir <target-root> \
#             --source-dir <claude-dir> \
#             --commit <sha> \
#             --timestamp <iso8601> \
#             [--manifest-file <file>]
#
# Modes:
#   (default)       Copy every manifest artifact to its target; write provenance.
#   --dry-run       Print the deployment plan; write nothing.
#   --verify        Diff deployed set against source; exit non-zero if drift found.
#
# --manifest-file <file>
#   Override the auto-generated manifest with a hand-supplied file (for testing
#   the write-scope fence with crafted rows). Each row: kind<TAB>source<TAB>target
#
# Provenance file written at <config-dir>/.portable-pack-provenance:
#   source_commit=<sha>
#   deployed_at=<iso8601>
#   source_repo=<source-dir>
#
# Write-scope fence: any target path resolving outside
#   <config-dir>/{skills,scripts}/
# causes an immediate non-zero exit.
#
# D5 — workflow exclusion:
# The enforcement plan's Phase 5 spike recorded "Does not load" for user-scope
# workflow discovery (~/.claude/workflows/ is not a harness discovery root).
# Workflow rows emitted by check-portability.sh --list-portable are therefore
# skipped by this script; workflows/ is never written under config-dir.
# The judgment fan-out tier (skill-review.js and siblings) remains project-scoped
# until a supported user-scope loading mechanism is confirmed.
set -euo pipefail

# ---------------------------------------------------------------------------
# Argument parsing
# ---------------------------------------------------------------------------
MODE="deploy" # deploy | dry-run | verify
CONFIG_DIR=""
SOURCE_DIR=""
COMMIT_SHA=""
TIMESTAMP=""
MANIFEST_FILE=""

while [[ $# -gt 0 ]]; do
	case "$1" in
	--dry-run)
		MODE="dry-run"
		shift
		;;
	--verify)
		MODE="verify"
		shift
		;;
	--config-dir)
		CONFIG_DIR="${2:?--config-dir requires a value}"
		shift 2
		;;
	--source-dir)
		SOURCE_DIR="${2:?--source-dir requires a value}"
		shift 2
		;;
	--commit)
		COMMIT_SHA="${2:?--commit requires a value}"
		shift 2
		;;
	--timestamp)
		TIMESTAMP="${2:?--timestamp requires a value}"
		shift 2
		;;
	--manifest-file)
		MANIFEST_FILE="${2:?--manifest-file requires a value}"
		shift 2
		;;
	*)
		printf 'Unknown argument: %s\n' "$1" >&2
		exit 1
		;;
	esac
done

# ---------------------------------------------------------------------------
# Validation
# ---------------------------------------------------------------------------
if [[ -z "$CONFIG_DIR" ]]; then
	printf 'Error: --config-dir is required\n' >&2
	exit 1
fi
if [[ -z "$SOURCE_DIR" ]]; then
	printf 'Error: --source-dir is required\n' >&2
	exit 1
fi
if [[ -z "$COMMIT_SHA" ]]; then
	printf 'Error: --commit is required\n' >&2
	exit 1
fi
if [[ -z "$TIMESTAMP" ]]; then
	printf 'Error: --timestamp is required\n' >&2
	exit 1
fi

# Resolve paths to absolute form
# mkdir -p CONFIG_DIR first so the cd succeeds even on a first-time deploy
# into a directory that does not yet exist.
mkdir -p "$CONFIG_DIR"
CONFIG_DIR="$(cd "$CONFIG_DIR" && pwd)"
SOURCE_DIR="$(cd "$SOURCE_DIR" && pwd)"

# ---------------------------------------------------------------------------
# Resolve the check-portability.sh script
# BASH_SOURCE[0] is this script; scripts/ is a sibling of the skill root.
# ---------------------------------------------------------------------------
_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
_SKILL_ROOT="$(cd "$_SCRIPT_DIR/.." && pwd)"
_CLAUDE_ROOT="$(cd "$_SKILL_ROOT/../.." && pwd)"
CHECK_PORTABILITY="$_CLAUDE_ROOT/skills/skill-review/scripts/check-portability.sh"

if [[ ! -f "$CHECK_PORTABILITY" ]]; then
	printf 'Error: check-portability.sh not found at %s\n' "$CHECK_PORTABILITY" >&2
	exit 1
fi

# ---------------------------------------------------------------------------
# Allowed target prefixes (write-scope fence)
# D5: workflows/ is intentionally excluded — user-scope workflow discovery is
# not supported (spike result: Does not load). See D5 in the header comment.
# ---------------------------------------------------------------------------
ALLOWED_PREFIXES=("skills/" "scripts/")

# ---------------------------------------------------------------------------
# is_allowed_target <target-path>
# Returns 0 if target is within an allowed prefix and contains no ".."
# ---------------------------------------------------------------------------
is_allowed_target() {
	local target="$1"

	# Reject any path containing ".." (path traversal)
	if [[ "$target" == *..* ]]; then
		return 1
	fi

	for prefix in "${ALLOWED_PREFIXES[@]}"; do
		if [[ "$target" == "${prefix}"* ]]; then
			return 0
		fi
	done
	return 1
}

# ---------------------------------------------------------------------------
# Build manifest: either from --manifest-file or from check-portability.sh
# ---------------------------------------------------------------------------
MANIFEST_ROWS=()
if [[ -n "$MANIFEST_FILE" ]]; then
	# Custom manifest (fence test path)
	while IFS=$'\t' read -r kind src target; do
		[[ -z "$kind" ]] && continue
		MANIFEST_ROWS+=("${kind}	${src}	${target}")
	done <"$MANIFEST_FILE"
else
	# Live manifest from the classifier
	while IFS=$'\t' read -r kind src target; do
		[[ -z "$kind" ]] && continue
		MANIFEST_ROWS+=("${kind}	${src}	${target}")
	done < <(/opt/homebrew/bin/bash "$CHECK_PORTABILITY" --list-portable "$SOURCE_DIR")
fi

# ---------------------------------------------------------------------------
# Filter and validate manifest rows
# D5: workflow rows are silently skipped (not an error; they are in the
# classifier output but excluded from user-scope deployment).
# Any non-workflow row resolving outside the allowed prefixes is a fence
# violation and causes an immediate non-zero exit.
# ---------------------------------------------------------------------------
DEPLOY_ROWS=()
SKIPPED_WORKFLOW_COUNT=0
for row in "${MANIFEST_ROWS[@]}"; do
	IFS=$'\t' read -r kind _src target <<<"$row"
	# D5: skip workflow rows — not loadable at user scope
	if [[ "$kind" == "workflow" ]]; then
		SKIPPED_WORKFLOW_COUNT=$((SKIPPED_WORKFLOW_COUNT + 1))
		continue
	fi
	if ! is_allowed_target "$target"; then
		printf 'FENCE VIOLATION: target "%s" is outside the allowed scope\n' "$target" >&2
		printf '  Allowed prefixes: skills/ scripts/\n' >&2
		exit 1
	fi
	DEPLOY_ROWS+=("$row")
done

# ---------------------------------------------------------------------------
# Mode: dry-run — print plan, write nothing
# ---------------------------------------------------------------------------
if [[ "$MODE" == "dry-run" ]]; then
	printf 'DRY RUN — no files will be written\n'
	printf 'Target root: %s\n' "$CONFIG_DIR"
	printf 'Source dir:  %s\n' "$SOURCE_DIR"
	printf 'Commit:      %s\n' "$COMMIT_SHA"
	printf 'Timestamp:   %s\n' "$TIMESTAMP"
	if [[ "$SKIPPED_WORKFLOW_COUNT" -gt 0 ]]; then
		printf '\nD5 — workflow deployment excluded (not loadable at user scope): %d workflow row(s) skipped\n' \
			"$SKIPPED_WORKFLOW_COUNT"
	fi
	printf '\nManifest (%d rows to deploy):\n' "${#DEPLOY_ROWS[@]}"
	for row in "${DEPLOY_ROWS[@]}"; do
		IFS=$'\t' read -r kind src target <<<"$row"
		printf '  [%s] %s -> %s\n' "$kind" "$src" "$target"
	done
	exit 0
fi

# ---------------------------------------------------------------------------
# Mode: verify — diff deployed set vs source, report drift and staleness.
# (workflow rows already excluded from DEPLOY_ROWS by the D5 filter above)
#
# DRIFT  — a deployed file differs from its source (out-of-band edit).
# STALE  — the provenance stamp's source_commit differs from --commit
#          (source has changed since the last deploy; re-deploy needed).
# ---------------------------------------------------------------------------
if [[ "$MODE" == "verify" ]]; then
	drift_found=0
	stale_found=0

	# -- Staleness check: read provenance and compare to --commit arg --
	PROVENANCE_FILE="$CONFIG_DIR/.portable-pack-provenance"
	if [[ ! -f "$PROVENANCE_FILE" ]]; then
		printf 'STALE: provenance file missing — deploy has not been run or was corrupted\n'
		stale_found=1
	else
		deployed_commit=""
		while IFS='=' read -r key val; do
			if [[ "$key" == "source_commit" ]]; then
				deployed_commit="$val"
				break
			fi
		done <"$PROVENANCE_FILE"
		if [[ "$deployed_commit" != "$COMMIT_SHA" ]]; then
			printf 'STALE: provenance source_commit=%s differs from --commit=%s (re-deploy needed)\n' \
				"$deployed_commit" "$COMMIT_SHA"
			stale_found=1
		fi
	fi

	# -- Drift check: compare each deployed artifact against its source --
	for row in "${DEPLOY_ROWS[@]}"; do
		IFS=$'\t' read -r kind src target <<<"$row"
		full_target="$CONFIG_DIR/$target"

		if [[ "$kind" == "skill" ]]; then
			# Verify skill directory: check each file within it
			if [[ ! -d "$full_target" ]]; then
				printf 'MISSING: %s (expected dir)\n' "$full_target"
				drift_found=1
				continue
			fi
			# Compare recursively
			while IFS= read -r -d '' src_file; do
				rel="${src_file#"${src}/"}"
				tgt_file="$full_target/$rel"
				if [[ ! -f "$tgt_file" ]]; then
					printf 'MISSING: %s\n' "$tgt_file"
					drift_found=1
				elif ! diff -q "$src_file" "$tgt_file" >/dev/null 2>&1; then
					printf 'DRIFT:   %s\n' "$tgt_file"
					drift_found=1
				fi
			done < <(find "$src" -type f -print0 | sort -z)
		else
			# Single file (shared-script)
			if [[ ! -f "$full_target" ]]; then
				printf 'MISSING: %s\n' "$full_target"
				drift_found=1
			elif ! diff -q "$src" "$full_target" >/dev/null 2>&1; then
				printf 'DRIFT:   %s\n' "$full_target"
				drift_found=1
			fi
		fi
	done

	if [[ "$drift_found" -eq 0 && "$stale_found" -eq 0 ]]; then
		printf 'OK — all deployed artifacts match source\n'
		exit 0
	else
		exit 1
	fi
fi

# ---------------------------------------------------------------------------
# Mode: deploy — copy artifacts, write provenance
# (workflow rows already excluded from DEPLOY_ROWS by the D5 filter above)
# ---------------------------------------------------------------------------
for row in "${DEPLOY_ROWS[@]}"; do
	IFS=$'\t' read -r kind src target <<<"$row"
	full_target="$CONFIG_DIR/$target"

	if [[ "$kind" == "skill" ]]; then
		# Recursive copy of the skill directory
		mkdir -p "$full_target"
		# Copy all files from source skill dir to target, preserving permissions
		while IFS= read -r -d '' src_file; do
			rel="${src_file#"${src}/"}"
			tgt_file="$full_target/$rel"
			tgt_dir="$(dirname "$tgt_file")"
			mkdir -p "$tgt_dir"
			cp -p "$src_file" "$tgt_file"
		done < <(find "$src" -type f -print0 | sort -z)
	else
		# Single file (shared-script)
		tgt_dir="$(dirname "$full_target")"
		mkdir -p "$tgt_dir"
		cp -p "$src" "$full_target"
	fi
done

# Write provenance stamp
PROVENANCE_FILE="$CONFIG_DIR/.portable-pack-provenance"
printf 'source_commit=%s\ndeployed_at=%s\nsource_repo=%s\n' \
	"$COMMIT_SHA" "$TIMESTAMP" "$SOURCE_DIR" >"$PROVENANCE_FILE"

if [[ "$SKIPPED_WORKFLOW_COUNT" -gt 0 ]]; then
	printf 'Note: D5 — %d workflow row(s) excluded (not loadable at user scope)\n' \
		"$SKIPPED_WORKFLOW_COUNT"
fi
printf 'Deployed %d artifacts to %s\n' "${#DEPLOY_ROWS[@]}" "$CONFIG_DIR"
printf 'Provenance written to %s\n' "$PROVENANCE_FILE"
exit 0
