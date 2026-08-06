# Package.swift Target Types

Quick reference for `PackageDescription` target factory methods and when to use each.
Use the narrowest factory that expresses the intent — do not use `.target()` where `.macro()`
or `.executableTarget()` is correct.

---

## Factory methods

### `.target(name:dependencies:path:sources:resources:swiftSettings:)`

Regular library target. The default choice for most source targets.

- Produces a module importable by other targets and products.
- Use for: public API targets, platform-conditional implementations, dev-only helpers that are
  not executables (e.g. `Playgrounds`).
- **Do not** add to `products` for dev-only targets (`Playgrounds`, `MyMacroClient`).

### `.executableTarget(name:dependencies:path:sources:)`

Executable target. Produces a runnable binary.

- Use for: developer-facing clients (`MyMacroClient`), example programs, CLI tools.
- **Do not** add to `products` when dev-only.
- Swift 5.3+: entry point via `@main` or top-level code in `main.swift`.

### `.macro(name:dependencies:swiftSettings:)`

Compiler plugin target. Introduced in Swift 5.9 (swift-tools-version: 5.9+).

- Must depend on `SwiftSyntax`, `SwiftSyntaxMacros`, and `SwiftCompilerPlugin`.
- Implement `CompilerPlugin` with `@main`; list macro types in `providingMacros`.
- **Coding-standards exemption:** `MyMacroImpl` is exempt from project coding-standards rules
  (no-Any, no-@escaping, etc.) because it must use SwiftSyntax APIs that violate those rules.
- Produces a `PluginProduct` automatically; do not add to `library` products.

### `.testTarget(name:dependencies:)`

Test target. Linked against XCTest / swift-testing.

- Name convention: `<SourceTarget>Tests`.
- For macro packages: depend on the public API target (`MyMacro`), not `MyMacroImpl`.
- Use `MacroTesting` + `swift-snapshot-testing` for macro round-trip tests.

### `.plugin(name:capability:dependencies:)`

Build tool or command plugin. Introduced in Swift 5.6.

- `capability:` is either `.buildTool()` or `.command(intent:permissions:)`.
- Plugin source must implement `BuildToolPlugin` or `CommandPlugin` with `@main`.
- No test target inside the plugin package itself; integration-test via a consumer package
  that declares the plugin as a dependency.

### `.binaryTarget(name:url:checksum:)` / `.binaryTarget(name:path:)`

Pre-compiled binary XCFramework. Not used for new source projects.

- `url:` + `checksum:` — hosted XCFramework (remote binary distribution).
- `path:` — local XCFramework path (testing before upload).
- See `project-distribute` for the workflow that produces these.

---

## `swiftSettings` for special archetypes

### Embedded

```swift
.unsafeFlags(["-enable-experimental-feature", "Embedded"])
```

Using `unsafeFlags` makes a package ineligible as an upstream dependency. Embedded packages
are always leaf packages (the executable is the product).

### Macro compiler plugin

No special `swiftSettings` needed beyond the standard dependencies. The `@CompilerPlugin`
conformance and `@main` entry point are sufficient.

---

## Platform declarations

Declare platforms in `Package.swift` at the package level, not per-target:

```swift
platforms: [
    .macOS(.v14),
    .iOS(.v17),
    .watchOS(.v10),
    .tvOS(.v17),
    .visionOS(.v1),
]
```

See `platform-deployment-minimums.md` for the minimum supported deployment versions.

---

## swift-tools-version floor by feature

| Feature | Minimum tools version |
|---|---|
| Regular targets | 5.0 |
| Plugins (`BuildToolPlugin` / `CommandPlugin`) | 5.6 |
| Macros (`.macro()`) | 5.9 |
| Package traits | 6.0 |
| Strict concurrency (recommended) | 6.0 |
