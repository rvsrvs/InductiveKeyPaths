# xcodebuild Reference

Raw `xcodebuild` usage — flags, schemes, destinations, and archiving. Use these references
only when the Xcode IDE is **not** running (i.e., `BUILD_ENV=xcodebuild` from
`detect-build-environment.sh`). When the IDE is running, prefer the MCP tools documented
in `../xcode-mcp/`.

## Files in this directory

| File | Contents |
|---|---|
| [01-BasicInvocation.md](01-BasicInvocation.md) | Common `xcodebuild` flags, build actions, and workspace vs project invocation |
| [02-SchemesAndDestinations.md](02-SchemesAndDestinations.md) | Listing and selecting schemes; specifying run destinations and simulators |
| [03-Archiving.md](03-Archiving.md) | `archive` action, `exportArchive`, and XCFramework assembly |

## When to use `xcodebuild`

- CI environments where the Xcode IDE is not running.
- Scripted headless builds (build servers, local scripts not run during an IDE session).
- `xcodebuild archive` invocations for XCFramework creation via `project-distribute`.

**In all other cases, prefer `BuildProject` MCP when Xcode IDE is open.**
