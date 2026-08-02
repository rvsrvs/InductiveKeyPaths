#!/opt/homebrew/bin/bash
# when: starting a Swift coding session (or before AST-aware agent steps) and you must prove
#   butler and swiftastlinttool are on PATH with runnable versions rather than re-deriving
#   which/type/--version checks by hand.
# usage: check-agent-swift-tools.sh [--json]
# approved: yes
#
# Top-level preflight for agent-oriented Swift syntax/AST CLIs discovered during
# tooling setup (SwiftButler → `butler`; swift-ast-lint → `swiftastlinttool`).
#
# Report-only: never installs tools. Prints human lines by default, or a stable
# JSON document with --json.
#
# Exit codes:
#   0  — every required tool resolves on PATH and answers --version
#   1  — at least one tool is missing, off-PATH, or broken (or bad usage)
#
# Optional env:
#   AGENT_SWIFT_TOOLS_SEARCH_PATHS  colon-separated dirs to scan when a tool is
#                                   not on PATH (default: ~/.grok/bin:~/.local/bin:
#                                   /opt/homebrew/bin:/usr/local/bin). Used for
#                                   OFF_PATH diagnostics and hermetic tests.

set -euo pipefail

readonly PROG_NAME="check-agent-swift-tools"

usage() {
	cat <<'EOF' >&2
usage: check-agent-swift-tools.sh [--json]

Prove agent Swift AST tools (butler, swiftastlinttool) are on PATH and runnable.
EOF
}

# Required tools in check order. Keep install hints in sync with tool_install_hint.
readonly REQUIRED_TOOLS=(butler swiftastlinttool)

tool_install_hint() {
	case "$1" in
	butler)
		printf '%s' 'brew trust cocoanetics/tap 2>/dev/null; brew install cocoanetics/tap/swiftbutler'
		;;
	swiftastlinttool)
		# SC2016: install hint is copy-paste prose — leave $HOME literal for the user.
		# shellcheck disable=SC2016
		printf '%s' 'curl -fsSL https://raw.githubusercontent.com/Ryu0118/swift-ast-lint/main/install.sh | INSTALL_DIR="$HOME/.grok/bin" bash'
		;;
	*)
		printf '%s' '(no install hint)'
		;;
	esac
}

json_escape() {
	local s="${1-}"
	s="${s//\\/\\\\}"
	s="${s//\"/\\\"}"
	s="${s//$'\n'/\\n}"
	s="${s//$'\r'/\\r}"
	s="${s//$'\t'/\\t}"
	printf '%s' "$s"
}

# First line of `tool --version`, trimmed. Empty if the probe fails.
# Avoid external filters (head/sed) so hermetic PATH stubs still work.
tool_version() {
	local bin="$1"
	local out
	if ! out="$("$bin" --version 2>/dev/null)"; then
		printf ''
		return 0
	fi
	# first line only
	out="${out%%$'\n'*}"
	# trim leading/trailing whitespace
	out="${out#"${out%%[![:space:]]*}"}"
	out="${out%"${out##*[![:space:]]}"}"
	printf '%s' "$out"
}

# Colon-separated search roots for OFF_PATH diagnostics.
search_roots() {
	local raw="${AGENT_SWIFT_TOOLS_SEARCH_PATHS:-}"
	if [[ -z "$raw" ]]; then
		raw="${HOME}/.grok/bin:${HOME}/.local/bin:/opt/homebrew/bin:/usr/local/bin"
	fi
	printf '%s' "$raw"
}

# If `name` is executable under a search root, print that absolute path; else empty.
find_off_path() {
	local name="$1"
	local roots root candidate
	roots="$(search_roots)"
	local IFS=':'
	# shellcheck disable=SC2086  # intentional split on colon-separated roots
	for root in ${roots}; do
		[[ -z "$root" ]] && continue
		candidate="${root%/}/${name}"
		if [[ -x "$candidate" ]]; then
			printf '%s' "$candidate"
			return 0
		fi
	done
	printf ''
}

# Probe one tool. Sets globals: _status _path _version _hint _off_path
# status ∈ ok | missing | off_path | broken
probe_tool() {
	local name="$1"
	_status="missing"
	_path=""
	_version=""
	_hint="$(tool_install_hint "$name")"
	_off_path=""

	local resolved
	resolved="$(command -v "$name" 2>/dev/null || true)"
	if [[ -n "$resolved" ]]; then
		_path="$resolved"
		_version="$(tool_version "$resolved")"
		if [[ -z "$_version" ]]; then
			_status="broken"
		else
			_status="ok"
		fi
		return 0
	fi

	_off_path="$(find_off_path "$name")"
	if [[ -n "$_off_path" ]]; then
		_status="off_path"
		_path="$_off_path"
		_version="$(tool_version "$_off_path")"
		return 0
	fi

	_status="missing"
}

print_human_line() {
	local name="$1" status="$2" path="$3" version="$4" hint="$5"
	case "$status" in
	ok)
		printf 'OK       %-18s %s  %s\n' "$name" "$path" "$version"
		;;
	broken)
		printf 'BROKEN   %-18s %s  (--version failed)\n' "$name" "$path"
		printf '         install/fix: %s\n' "$hint"
		;;
	off_path)
		printf 'OFF_PATH %-18s %s' "$name" "$path"
		if [[ -n "$version" ]]; then
			printf '  %s' "$version"
		fi
		printf '  (not on PATH)\n'
		printf '         add its directory to PATH, or: %s\n' "$hint"
		;;
	missing)
		printf 'MISSING  %-18s %s\n' "$name" "$hint"
		;;
	esac
}

main() {
	local json=0
	while [[ $# -gt 0 ]]; do
		case "$1" in
		--json)
			json=1
			shift
			;;
		-h | --help)
			usage
			return 0
			;;
		*)
			echo "${PROG_NAME}: unknown argument: $1" >&2
			usage
			return 1
			;;
		esac
	done

	local name failed=0
	local -a names=() statuses=() paths=() versions=() hints=()

	for name in "${REQUIRED_TOOLS[@]}"; do
		probe_tool "$name"
		names+=("$name")
		statuses+=("$_status")
		paths+=("$_path")
		versions+=("$_version")
		hints+=("$_hint")
		if [[ "$_status" != "ok" ]]; then
			failed=1
		fi
	done

	if [[ "$json" -eq 1 ]]; then
		local i first=1 ok_bool="true"
		[[ "$failed" -eq 1 ]] && ok_bool="false"
		printf '{\n  "ok": %s,\n  "tools": [\n' "$ok_bool"
		for i in "${!names[@]}"; do
			[[ "$first" -eq 1 ]] || printf ',\n'
			first=0
			printf '    {\n'
			printf '      "name": "%s",\n' "$(json_escape "${names[$i]}")"
			printf '      "status": "%s",\n' "$(json_escape "${statuses[$i]}")"
			if [[ -n "${paths[$i]}" ]]; then
				printf '      "path": "%s",\n' "$(json_escape "${paths[$i]}")"
			else
				printf '      "path": null,\n'
			fi
			if [[ -n "${versions[$i]}" ]]; then
				printf '      "version": "%s",\n' "$(json_escape "${versions[$i]}")"
			else
				printf '      "version": null,\n'
			fi
			printf '      "install_hint": "%s"\n' "$(json_escape "${hints[$i]}")"
			printf '    }'
		done
		printf '\n  ]\n}\n'
	else
		local i
		for i in "${!names[@]}"; do
			print_human_line "${names[$i]}" "${statuses[$i]}" "${paths[$i]}" "${versions[$i]}" "${hints[$i]}"
		done
		if [[ "$failed" -eq 1 ]]; then
			echo "${PROG_NAME}: one or more required agent Swift tools are not ready" >&2
		else
			echo "${PROG_NAME}: all required agent Swift tools OK"
		fi
	fi

	return "$failed"
}

main "$@"
