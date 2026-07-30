#!/opt/homebrew/bin/bash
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
