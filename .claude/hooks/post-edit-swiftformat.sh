#!/usr/bin/env bash
# post-edit-swiftformat.sh — PostToolUse: format edited/written Swift files.
#
# Path comes from the hook stdin JSON. Do NOT use CLAUDE_FILE_PATH — neither
# Claude Code nor Grok inject that variable (Grok only guarantees
# CLAUDE_PROJECT_DIR / GROK_WORKSPACE_ROOT). Referencing an unset var under
# `set -u` or a harness that treats $VAR as required surfaces as repeated
# "required env var not set" on every Edit/Write.
#
# Grok uses camelCase toolInput; Claude Code uses snake_case tool_input.
# Write/Edit paths may appear as file_path or filePath.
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

input="$(cat || true)"
[[ -z "${input}" ]] && exit 0

f="$(printf '%s' "${input}" | jq -r '
  .toolInput.file_path
  // .tool_input.file_path
  // .toolInput.filePath
  // .tool_input.filePath
  // .toolInput.path
  // .tool_input.path
  // empty
' 2>/dev/null || true)"

[[ -z "${f}" || "${f}" == "null" ]] && exit 0
[[ "${f}" == *.swift ]] || exit 0
[[ -f "${f}" ]] || exit 0
command -v swiftformat >/dev/null 2>&1 || exit 0
swiftformat "${f}" --quiet 2>/dev/null || true
exit 0
