#!/usr/bin/env bats
# Tests for .claude/scripts/check-agent-swift-tools.sh — PATH + --version preflight
# for butler and swiftastlinttool. Hermetic: stub PATH and optional off-PATH dirs;
# never touches host Homebrew installs.
#
# shellcheck shell=bats

load 'lib/test-utils.bash'

setup() {
	SCRIPT="$(git rev-parse --show-toplevel)/.claude/scripts/check-agent-swift-tools.sh"
	FIXTURE="$(mktemp -d)"
	STUB_BIN="$FIXTURE/bin"
	OFF_DIR="$FIXTURE/off"
	mkdir -p "$STUB_BIN" "$OFF_DIR"
	_OLD_PATH="$PATH"
	_OLD_PWD="$PWD"
	cd "$FIXTURE" || return 1
}

teardown() {
	cd "$_OLD_PWD" || true
	PATH="$_OLD_PATH"
	rm -rf "$FIXTURE"
	unset FIXTURE STUB_BIN OFF_DIR _OLD_PATH _OLD_PWD SCRIPT
}

# Install a stub tool that prints a version on --version (and 0 otherwise).
stub_versioned() {
	local name="$1" version="$2" dest="${3:-$STUB_BIN}"
	cat >"$dest/$name" <<EOF
#!/opt/homebrew/bin/bash
if [[ "\${1-}" == "--version" ]]; then
  printf '%s\n' '$version'
  exit 0
fi
exit 0
EOF
	chmod +x "$dest/$name"
}

# PATH = stubs only (+ brew bash for shebang helpers if needed via host resolve in script)
use_stub_path() {
	PATH="$STUB_BIN"
}

@test "both tools on PATH with --version → exit 0" {
	stub_versioned butler 1.0.0
	stub_versioned swiftastlinttool 0.3.1
	use_stub_path

	run "$BREW_BASH" "$SCRIPT"
	[ "$status" -eq 0 ]
	[[ "$output" == *"OK"*"butler"* ]]
	[[ "$output" == *"OK"*"swiftastlinttool"* ]]
	[[ "$output" == *"all required agent Swift tools OK"* ]]
}

@test "missing both tools → exit 1 and MISSING lines" {
	use_stub_path
	# No off-path hits either
	export AGENT_SWIFT_TOOLS_SEARCH_PATHS="$OFF_DIR"

	run "$BREW_BASH" "$SCRIPT"
	[ "$status" -eq 1 ]
	[[ "$output" == *"MISSING"*"butler"* ]]
	[[ "$output" == *"MISSING"*"swiftastlinttool"* ]]
	[[ "$output" == *"cocoanetics/tap/swiftbutler"* ]]
	[[ "$output" == *"swift-ast-lint"* ]]
}

@test "one missing → exit 1" {
	stub_versioned butler 1.0.0
	use_stub_path
	export AGENT_SWIFT_TOOLS_SEARCH_PATHS="$OFF_DIR"

	run "$BREW_BASH" "$SCRIPT"
	[ "$status" -eq 1 ]
	[[ "$output" == *"OK"*"butler"* ]]
	[[ "$output" == *"MISSING"*"swiftastlinttool"* ]]
}

@test "off-PATH executable → OFF_PATH and exit 1" {
	stub_versioned butler 1.0.0
	stub_versioned swiftastlinttool 0.3.1 "$OFF_DIR"
	use_stub_path
	export AGENT_SWIFT_TOOLS_SEARCH_PATHS="$OFF_DIR"

	run "$BREW_BASH" "$SCRIPT"
	[ "$status" -eq 1 ]
	[[ "$output" == *"OK"*"butler"* ]]
	[[ "$output" == *"OFF_PATH"*"swiftastlinttool"* ]]
	[[ "$output" == *"not on PATH"* ]]
}

@test "broken --version → BROKEN and exit 1" {
	# stub that fails --version
	cat >"$STUB_BIN/butler" <<'EOF'
#!/opt/homebrew/bin/bash
exit 1
EOF
	chmod +x "$STUB_BIN/butler"
	stub_versioned swiftastlinttool 0.3.1
	use_stub_path
	export AGENT_SWIFT_TOOLS_SEARCH_PATHS="$OFF_DIR"

	run "$BREW_BASH" "$SCRIPT"
	[ "$status" -eq 1 ]
	[[ "$output" == *"BROKEN"*"butler"* ]]
}

@test "--json success shape" {
	stub_versioned butler 1.0.0
	stub_versioned swiftastlinttool 0.3.1
	use_stub_path

	run "$BREW_BASH" "$SCRIPT" --json
	[ "$status" -eq 0 ]
	[[ "$output" == *'"ok": true'* ]]
	[[ "$output" == *'"name": "butler"'* ]]
	[[ "$output" == *'"status": "ok"'* ]]
	[[ "$output" == *'"version": "1.0.0"'* ]]
	[[ "$output" == *'"name": "swiftastlinttool"'* ]]
	[[ "$output" == *'"version": "0.3.1"'* ]]
}

@test "--json failure sets ok false" {
	use_stub_path
	export AGENT_SWIFT_TOOLS_SEARCH_PATHS="$OFF_DIR"

	run "$BREW_BASH" "$SCRIPT" --json
	[ "$status" -eq 1 ]
	[[ "$output" == *'"ok": false'* ]]
	[[ "$output" == *'"status": "missing"'* ]]
	[[ "$output" == *'"install_hint":'* ]]
}

@test "unknown flag → exit 1" {
	run "$BREW_BASH" "$SCRIPT" --nope
	[ "$status" -eq 1 ]
	[[ "$output" == *"unknown argument"* ]]
}
