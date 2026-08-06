# Xcode MCP Tools Inventory

All tools require the Xcode IDE to be running. Check `BUILD_ENV=mcp` first.

---

## Build and test tools

| MCP tool | `xcodebuild` equivalent | When to use |
|---|---|---|
| `BuildProject` | `xcodebuild build` / `xcodebuild archive` | Build a scheme; archive for distribution |
| `RunAllTests` | `xcodebuild test` | Run all tests in the active scheme |
| `RunSomeTests` | `xcodebuild test -only-testing:` | Run a specific test class or method |
| `GetBuildLog` | Parse `.xcresult` bundle | Retrieve build output after `BuildProject` |
| `GetTestList` | `xcodebuild -list` + inspect scheme | List all test targets and cases |

### `BuildProject`

Primary build gate. Accepts a scheme name and optional build settings. Routes through the
IDE rather than spawning a separate `xcodebuild` process.

```text
BuildProject(
  scheme: "MyLibrary",
  configuration: "Release",    // optional; defaults to scheme's default
  destination: "..."           // optional; uses active run destination if omitted
)
```

For `xcodebuild archive` invocations (XCFramework creation), `project-distribute` calls
`BuildProject` with the archive action — do not invoke `xcodebuild archive` directly when
the IDE is running.

### `RunAllTests`

Runs all tests in the active scheme. Equivalent to `xcodebuild test` but uses the IDE's
active run destination.

### `RunSomeTests`

Runs a subset of tests. Accepts a list of test identifiers in the form
`TargetName/TestClassName/testMethodName`.

### `GetBuildLog`

Retrieves the most recent build log. Use after `BuildProject` to inspect errors and
warnings without reading `.xcresult` bundles manually.

---

## Diagnostics and inspection tools

| MCP tool | Purpose |
|---|---|
| `XcodeListNavigatorIssues` | List current issue navigator entries (errors, warnings) |
| `XcodeRefreshCodeIssuesInFile` | Refresh diagnostics for a specific source file |
| `GetCrashIssueLogs` | Retrieve crash reports from the Xcode organizer |
| `GetFieldPerformanceIssueLogs` | Retrieve field performance issue logs |
| `GetTopCrashIssues` | Summary of top crash issues |
| `GetTopFieldPerformanceIssues` | Summary of top field performance issues |

---

## Project and file tools

| MCP tool | Purpose |
|---|---|
| `XcodeListSchemes` | List all schemes in the open workspace/project |
| `XcodeListRunDestinations` | List available run destinations (devices, simulators) |
| `XcodeSwitchScheme` | Set the active scheme |
| `XcodeSwitchRunDestination` | Set the active run destination |
| `XcodeRead` | Read a file via the IDE (respects Xcode's file graph) |
| `XcodeWrite` | Write a file via the IDE |
| `XcodeUpdate` | Update file content |
| `XcodeMV` | Move/rename a file and update references |
| `XcodeRM` | Delete a file and remove it from the project |
| `XcodeMakeDir` | Create a directory and add it to the project |
| `XcodeGlob` | Glob files within the project tree |
| `XcodeGrep` | Search for text within project files |
| `XcodeLS` | List files in a directory within the project |
| `GetFileCompilerFlags` | Get the compiler flags for a specific file |
| `UpdateFileCompilerFlags` | Set per-file compiler flags |
| `GetTargetBuildSettings` | Get resolved build settings for a target |
| `UpdateTargetBuildSetting` | Set a build setting on a target |
| `AddEntitlement` | Add an entitlement to a target |
| `AddInfoPlist` | Add or update an Info.plist key |

---

## Debugging and device tools

| MCP tool | Purpose |
|---|---|
| `RunProject` | Run the app in a simulator or on a device |
| `StopProject` | Stop a running project |
| `InvokeDebuggerCommand` | Run an LLDB command in the active debug session |
| `GetConsoleOutput` | Retrieve console output from a running app |
| `DeviceInteractionStartSession` | Start a device interaction session |
| `DeviceInteractionEndSession` | End a device interaction session |
| `DeviceInteractionInstallAndRun` | Install and run an app on a device |
| `DeviceInteractionSynthesize` | Synthesize UI events on a device |
| `DeviceInteractionStartWorkspaceSession` | Start a workspace-level device session |

---

## Documentation and localization tools

| MCP tool | Purpose |
|---|---|
| `DocumentationSearch` | Search Xcode documentation (local, newer than training data) |
| `RenderPreview` | Render a SwiftUI preview |
| `LocalizationPlanner` | Plan localization changes |
| `StringCatalogRead` | Read a `.xcstrings` string catalog |
| `StringCatalogEdit` | Edit entries in a string catalog |
| `StringCatalogContext` | Get context for a localization key |
| `RunCodeSnippet` | Run a Swift code snippet in a playground context |

---

## MCP vs `xcodebuild` decision summary

| Situation | Use |
|---|---|
| Xcode IDE is running | MCP (`BuildProject`, `RunAllTests`, etc.) |
| CI / headless build server | `xcodebuild` (see `../xcodebuild/`) |
| Need to archive for XCFramework (IDE running) | `BuildProject` with archive action via `project-distribute` |
| Need to archive for XCFramework (headless) | `xcodebuild archive` directly (see `../xcodebuild/03-Archiving.md`) |
| Reading documentation | `DocumentationSearch` — always prefer this over training-data recall |
