#!/usr/bin/env bash
# deploy-cmd-lib.sh — sourceable verify/deploy modes for deploy.sh.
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
[[ -n "${_DEPLOY_CMD_LIB_SOURCED:-}" ]] && return 0
_DEPLOY_CMD_LIB_SOURCED=1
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
require_test_isolation "deploy-cmd-lib.sh" || {
    unset _DEPLOY_CMD_LIB_SOURCED
    return 1
}

: "${CONFIG_DIR:=}"
: "${COMMIT_SHA:=}"
: "${TIMESTAMP:=}"
: "${SOURCE_DIR:=}"

deploy_verify_staleness() {
	local deployed_commit key val
	PROVENANCE_FILE="$CONFIG_DIR/.portable-pack-provenance"
	if [[ ! -f "$PROVENANCE_FILE" ]]; then
		printf 'STALE: provenance file missing — deploy has not been run or was corrupted\n'
		stale_found=1
		return
	fi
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
}

deploy_verify_one_row() {
	local kind="$1" src="$2" target="$3"
	local full_target="$CONFIG_DIR/$target" src_file rel tgt_file
	if [[ "$kind" == "skill" ]]; then
		if [[ ! -d "$full_target" ]]; then
			printf 'MISSING: %s (expected dir)\n' "$full_target"
			drift_found=1
			return
		fi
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
		if [[ ! -f "$full_target" ]]; then
			printf 'MISSING: %s\n' "$full_target"
			drift_found=1
		elif ! diff -q "$src" "$full_target" >/dev/null 2>&1; then
			printf 'DRIFT:   %s\n' "$full_target"
			drift_found=1
		fi
	fi
}

deploy_run_verify() {
	local row kind src target
	drift_found=0
	stale_found=0
	deploy_verify_staleness
	for row in "${DEPLOY_ROWS[@]}"; do
		IFS=$'\t' read -r kind src target <<<"$row"
		deploy_verify_one_row "$kind" "$src" "$target"
	done
	if [[ "$drift_found" -eq 0 && "$stale_found" -eq 0 ]]; then
		printf 'OK — all deployed artifacts match source\n'
		exit 0
	fi
	exit 1
}

deploy_copy_one_row() {
	local kind="$1" src="$2" target="$3"
	local full_target="$CONFIG_DIR/$target" src_file rel tgt_file tgt_dir
	if [[ "$kind" == "skill" ]]; then
		mkdir -p "$full_target"
		while IFS= read -r -d '' src_file; do
			rel="${src_file#"${src}/"}"
			tgt_file="$full_target/$rel"
			tgt_dir="$(dirname "$tgt_file")"
			mkdir -p "$tgt_dir"
			cp -p "$src_file" "$tgt_file"
		done < <(find "$src" -type f -print0 | sort -z)
	else
		tgt_dir="$(dirname "$full_target")"
		mkdir -p "$tgt_dir"
		cp -p "$src" "$full_target"
	fi
}

deploy_run_copy() {
	local row kind src target
	for row in "${DEPLOY_ROWS[@]}"; do
		IFS=$'\t' read -r kind src target <<<"$row"
		deploy_copy_one_row "$kind" "$src" "$target"
	done
	PROVENANCE_FILE="$CONFIG_DIR/.portable-pack-provenance"
	printf 'source_commit=%s\ndeployed_at=%s\nsource_repo=%s\n' \
		"$COMMIT_SHA" "$TIMESTAMP" "$SOURCE_DIR" >"$PROVENANCE_FILE"
	if [[ "$SKIPPED_WORKFLOW_COUNT" -gt 0 ]]; then
		printf 'Note: D5 — %d workflow row(s) excluded (not loadable at user scope)\n' \
			"$SKIPPED_WORKFLOW_COUNT"
	fi
	printf 'Deployed %d artifacts to %s\n' "${#DEPLOY_ROWS[@]}" "$CONFIG_DIR"
	printf 'Provenance written to %s\n' "$PROVENANCE_FILE"
}
