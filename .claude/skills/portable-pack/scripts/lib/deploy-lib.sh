#!/usr/bin/env bash
# deploy-lib.sh — sourceable fence/manifest helpers for deploy.sh.
# Not an executable. No set -e. Do not clobber SCRIPT_DIR.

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
[[ -n "${_DEPLOY_LIB_SOURCED:-}" ]] && return 0
_DEPLOY_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
_iso_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../scripts/lib" 2>/dev/null && pwd)" || _iso_dir=""
if [[ -n "$_iso_dir" && -f "$_iso_dir/test-isolation.sh" ]]; then
    # shellcheck source=/dev/null
    source "$_iso_dir/test-isolation.sh"
else
    require_test_isolation() {
        local lib_name="${1:-unknown library}"
        if [[ -n "${BATS_TEST_FILENAME:-}" && -z "${PROJECT_ROOT:-}" ]]; then
            echo "ERROR: PROJECT_ROOT must be set before sourcing ${lib_name} in tests" >&2
            return 1
        fi
        return 0
    }
fi
unset _iso_dir
require_test_isolation "deploy-lib.sh" || {
    unset _DEPLOY_LIB_SOURCED
    return 1
}

: "${CONFIG_DIR:=}"
: "${SOURCE_DIR:=}"
: "${MANIFEST_FILE:=}"
: "${CHECK_PORTABILITY:=}"

is_allowed_target() {
	local target="$1"
	local prefix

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

load_manifest_rows() {
	MANIFEST_ROWS=()
	local kind src target
	if [[ -n "$MANIFEST_FILE" ]]; then
		while IFS=$'\t' read -r kind src target; do
			[[ -z "$kind" ]] && continue
			MANIFEST_ROWS+=("${kind}	${src}	${target}")
		done <"$MANIFEST_FILE"
	else
		while IFS=$'\t' read -r kind src target; do
			[[ -z "$kind" ]] && continue
			MANIFEST_ROWS+=("${kind}	${src}	${target}")
		done < <(/opt/homebrew/bin/bash "$CHECK_PORTABILITY" --list-portable "$SOURCE_DIR")
	fi
}

filter_deploy_rows() {
	DEPLOY_ROWS=()
	SKIPPED_WORKFLOW_COUNT=0
	local row kind _src target
	for row in "${MANIFEST_ROWS[@]}"; do
		IFS=$'\t' read -r kind _src target <<<"$row"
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
}

deploy_print_dry_run() {
	local row kind src target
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
}
