# Xcode MCP Tools Reference

The `xcode-tools` MCP server exposes Xcode IDE capabilities as callable tools. All tools
in this family require the **Xcode IDE to be running** — they are not available in headless
CI environments.

## Files in this directory

| File | Contents |
|---|---|
| [01-MCPTools.md](01-MCPTools.md) | Full tool inventory, parameter summary, and when to use each vs raw `xcodebuild` |

## When MCP tools are available

Use `detect-build-environment.sh` to confirm `BUILD_ENV=mcp` before calling these tools.
If `BUILD_ENV=xcodebuild`, use the `references/xcodebuild/` references instead.

## Routing rule

`block-raw-build.sh` enforces this routing at the commit gate: raw `swift build` and
`xcodebuild` invocations are blocked when the Xcode IDE is open. Always prefer MCP.
