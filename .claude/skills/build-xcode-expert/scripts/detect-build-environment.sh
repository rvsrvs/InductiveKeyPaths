#!/opt/homebrew/bin/bash
# Detect whether the Xcode IDE is running and emit a routing token.
# when: build-xcode-expert Step 1 — choose MCP vs xcodebuild before invoking a build
# usage: detect-build-environment.sh
# outputs: BUILD_ENV=mcp|xcodebuild|unavailable
# approved: yes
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
