# Build Failure Interpretation

## The reflect-before-fix rule

**Collect all errors before fixing any.** The build is the most expensive step; mine
each run for maximum signal:

1. **Collect** — read the complete diagnostic set (every error AND warning, plus
   Expected-vs-Actual evidence from test failures).
2. **Diagnose** — identify the root-cause class in one pass; group symptoms that share
   a cause.
3. **Fix all instances** of each diagnosed cause together, then re-run once.

Fixing one error and immediately rebuilding wastes a full build per error.

---

## Reading MCP build output

After `BuildProject`, call `GetBuildLog` to retrieve the structured build output.
Use `XcodeListNavigatorIssues` for the current issue navigator state.

The error list from `GetBuildLog` includes:

- File path and line number
- Error message and category
- Fix-it suggestions (when available)

## Reading `xcodebuild` output

`xcodebuild` emits output in the format:

```text
<file>:<line>:<column>: error: <message>
<file>:<line>:<column>: warning: <message>
<file>:<line>:<column>: note: <message>
```

Errors propagate upward: a single missing type can generate dozens of secondary errors.
**Find the first error in the first file mentioned** — that is almost always the root cause.

---

## Common error patterns and root causes

### Missing type / module not found

```text
error: cannot find type 'Foo' in scope
error: no such module 'MyLibrary'
```

**Root causes:**

- Module not listed in target `dependencies:` in `Package.swift`
- Target name typo in `dependencies:` array
- Missing `import MyLibrary` statement
- For Tuist: `tuist generate` not run after editing `Project.swift`

### Type does not conform to protocol

```text
error: type 'Foo' does not conform to protocol 'Bar'
```

**Root causes:**

- Missing required protocol member; the error's `note:` lines identify which members
- Conditional conformance not satisfied
- Protocol witness type mismatch (see `swift-compiler-expert/references/generics/`)

### Sendability / concurrency errors

```text
error: sending 'x' risks causing data races
warning: passing argument of non-sendable type 'Foo' into async context
```

**Root causes:**

- Type needs `Sendable` conformance or `@unchecked Sendable` (if invariants are maintained)
- Closure captures a non-`Sendable` value across an isolation boundary
- Actor-isolated property accessed from non-isolated context

### Module interface / ABI errors

```text
error: cannot load underlying module for 'C'
error: could not build Objective-C module 'SystemConfiguration'
```

**Root causes:**

- Missing framework in target's `frameworks:` list
- Build setting `FRAMEWORK_SEARCH_PATHS` not set
- Deployment target too low for the framework

### Macro expansion errors

```text
error: expected macro 'foo' to produce a single declaration
error: 'MacroExpansionContext' protocol requirement not satisfied
```

See `swift-macro-expert` for macro-specific diagnostics.

---

## Diagnostic cascade: finding the root error

When a build emits 50+ errors, follow this triage order:

1. Find errors in `Package.swift` or project manifest first — a bad dependency declaration
   cascades into every consuming file.
2. Find the first error by file path — compiler errors reported in order of compilation
   usually point to the root cause file.
3. Look for `note:` lines attached to errors — they identify the original declaration
   that caused the downstream failure.
4. Look for "in module" errors — a problem in a dependency cascades into all consumers.

---

## Structured result bundle

For CI, use `-resultBundlePath` to capture a `.xcresult` bundle:

```bash
xcodebuild test \
  -scheme MyLibrary \
  -destination 'platform=macOS' \
  -resultBundlePath build/result.xcresult
```

Parse with `xcrun xcresulttool`:

```bash
xcrun xcresulttool get --path build/result.xcresult --format json
```
