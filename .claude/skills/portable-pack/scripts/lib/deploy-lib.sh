#!/opt/homebrew/bin/bash
# deploy-lib.sh — sourceable fence/manifest helpers for deploy.sh.
# Not an executable. No set -e. Do not clobber SCRIPT_DIR.

[[ -n "${_DEPLOY_LIB_SOURCED:-}" ]] && return 0
_DEPLOY_LIB_SOURCED=1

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
