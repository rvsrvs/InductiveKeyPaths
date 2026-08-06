# `@CompilerPlugin` Module Setup and Coding-Standards Exemption

Swift macro implementations require a multi-target `Package.swift` layout. The
`@CompilerPlugin` module (`MyMacroImpl` by convention) is the implementation target; it
must **not** be exposed as a library product. `04-CompilerPluginModuleSetup.md` covers
the target setup rules, the coding-standards exemption record, and the `@main` plugin
registration pattern.

---

## Canonical layout pointer

The full folder tree for the macro package archetype — including `MyMacro/`, `MyMacroImpl/`,
`MyMacroClient/`, `Playgrounds/`, and `MyMacroTests/` — is defined and maintained in:

```text
project-create/references/canonical-layouts.md  §  Package track — macro
```

Do **not** reproduce or paraphrase the folder tree here. Read that section directly for
the authoritative layout.

---

## `Package.swift` target structure

The minimum target set for a macro package:

```swift
.macro(
    name: "MyMacroImpl",
    dependencies: [
        .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
        .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
    ]
)
.target(name: "MyMacro", dependencies: ["MyMacroImpl"])
.executableTarget(name: "MyMacroClient", dependencies: ["MyMacro"])   // dev only; no product
.target(name: "Playgrounds", dependencies: ["MyMacro"])               // dev only; no product
.testTarget(name: "MyMacroTests", dependencies: ["MyMacro", /* MacroTesting */])
```

**Critical rules:**

- `MyMacroImpl` uses the `.macro(name:dependencies:)` factory — not `.target`.
  This factory links the module as a compiler plugin and prevents it from appearing as a
  library product.
- `MyMacroClient` and `Playgrounds` must **not** appear in the `products:` array. They are
  dev-only and must not be installable as library products.
- The public API target (`MyMacro`) declares the macro with `#externalMacro(module:type:)`.
  It imports only `MyMacroImpl` — never `SwiftSyntaxMacros` or `SwiftCompilerPlugin`
  directly.

---

## `@main` plugin registration

The `@CompilerPlugin` conformance is the entrypoint that tells the Swift toolchain which
macros to register. All macros in the plugin must be listed in `providingMacros`:

```swift
// Sources/MyMacroImpl/Plugin.swift
import SwiftCompilerPlugin
import SwiftSyntaxMacros

@main
struct MyMacroPlugin: CompilerPlugin {
    let providingMacros: [any Macro.Type] = [
        StringifyMacro.self,
        AutoInitMacro.self,
        // Add every public macro implementation type here
    ]
}
```

A macro implementation type omitted from `providingMacros` will compile but the
compiler will not be able to expand it — expansion silently produces no output.

---

## Coding-standards exemption

**`MyMacroImpl` is exempt from the project's coding-standards linter.**

### Why the exemption exists

The `MyMacroImpl` target imports `SwiftSyntaxMacros` and `SwiftCompilerPlugin` — frameworks
that generate and manipulate source code. The expansion bodies routinely contain patterns
that the coding-standards linter (`SwiftProjectRules`) flags as violations:

| Linter rule | Why it fires in `MyMacroImpl` | Exemption rationale |
|---|---|---|
| No `Any` | Macro protocols use `any Macro.Type` in `providingMacros` | Required by `CompilerPlugin` protocol |
| Typed throws | Expansion methods throw untyped `Error` | Required by protocol conformance signatures |
| No top-level functions | Helper functions used in expansion bodies | Macro modules are not library code |
| No `@escaping` | Some diagnostic helper closures require `@escaping` | Diagnostic API shape |

### How the exemption is recorded in `Package.swift`

No special `swiftSettings` entry is needed to suppress the linter — the linter is invoked
by the agent, not the build system. The exemption is **documented** here and enforced by
convention: agents must not run `SwiftProjectRules` on files under `Sources/MyMacroImpl/`.

When running the linter during phase implementation, pass only the public API target's
sources:

```bash
swift run --package-path "$(git rev-parse --show-toplevel)/.claude/skills/swift-project-rules/SwiftProjectRules" \
  SwiftProjectRules Sources/MyMacro/
# NOT Sources/MyMacroImpl/
```

### What is still required in `MyMacroImpl`

The exemption is scoped to coding-standards linter rules only. These requirements still apply:

- `#!/opt/homebrew/bin/bash` shebang on any shell scripts in the package (bash-5 policy)
- Zero build warnings (the project's `Package.swift` treats warnings as errors)
- MacroTesting snapshot tests covering all expansion paths and all diagnostic paths

---

## MacroTesting integration

The `MyMacroTests` target depends on the `MacroTesting` library (from
`swift-snapshot-testing`). Use `assertMacroExpansion(...)` to record expansion
snapshots:

```swift
import MacroTesting
import XCTest

final class StringifyMacroTests: XCTestCase {
    func testStringify() {
        assertMacroExpansion(
            """
            let x = #stringify(42 + 8)
            """,
            expandedSource: """
            let x = (42 + 8, "42 + 8")
            """,
            macros: ["stringify": StringifyMacro.self]
        )
    }
}
```

Re-record snapshots when the expansion output changes intentionally:

```bash
# Set the environment variable before running tests to accept new snapshots:
RECORD_MACROS=1 swift test
```

See CLAUDE.md § Tools → Macro re-record for the full re-record procedure (§10.5).
