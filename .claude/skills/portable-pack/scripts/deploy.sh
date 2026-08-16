#!/usr/bin/env bash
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
# shellcheck source-path=SCRIPTDIR source=lib/deploy-lib.sh
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/deploy-lib.sh"
# shellcheck source-path=SCRIPTDIR source=lib/deploy-cmd-lib.sh
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/deploy-cmd-lib.sh"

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
_SKILL_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
_CLAUDE_ROOT="$(cd "$_SKILL_ROOT/../.." && pwd)"
CHECK_PORTABILITY="$_CLAUDE_ROOT/skills/skill-review/scripts/check-portability.sh"

if [[ ! -f "$CHECK_PORTABILITY" ]]; then
	printf 'Error: check-portability.sh not found at %s\n' "$CHECK_PORTABILITY" >&2
	exit 1
fi

# D5: workflows/ is intentionally excluded — user-scope workflow discovery is
# not supported (spike result: Does not load). See D5 in the header comment.
ALLOWED_PREFIXES=("skills/" "scripts/")

load_manifest_rows
filter_deploy_rows

if [[ "$MODE" == "dry-run" ]]; then
	deploy_print_dry_run
	exit 0
fi
if [[ "$MODE" == "verify" ]]; then
	deploy_run_verify
fi
deploy_run_copy
exit 0
