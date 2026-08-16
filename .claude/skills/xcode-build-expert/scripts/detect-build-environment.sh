#!/usr/bin/env bash
# Detect whether the Xcode IDE is running and emit a routing token.
# when: xcode-build-expert Step 1 — choose MCP vs xcodebuild before invoking a build
# usage: detect-build-environment.sh
# outputs: BUILD_ENV=mcp|xcodebuild|unavailable
# approved: yes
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

xcode_installed=false
xcode_running=false

# Check if Xcode is installed
if [[ -d "/Applications/Xcode.app" ]] ||
	xcode-select -p >/dev/null 2>&1; then
	xcode_installed=true
fi

if [[ "$xcode_installed" == "false" ]]; then
	echo "BUILD_ENV=unavailable"
	exit 0
fi

# Detect whether the Xcode IDE process is currently running.
# pgrep returns 0 if at least one match found, 1 if no match.
if pgrep -x "Xcode" >/dev/null 2>&1; then
	xcode_running=true
fi

if [[ "$xcode_running" == "true" ]]; then
	echo "BUILD_ENV=mcp"
else
	echo "BUILD_ENV=xcodebuild"
fi
