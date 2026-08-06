# Embedded Swift Build Constraints

Embedded Swift is a restricted subset of Swift for bare-metal and embedded OS targets.
Build rules differ significantly from standard Apple platform builds.

## Project layout cross-reference

The canonical folder layout for the `embedded` archetype is documented in:

```text
.claude/skills/project-create/references/canonical-layouts.md  (§ Package track — embedded)
```

## Package.swift configuration

Embedded Swift uses a custom platform declaration — no standard deployment target applies:

```swift
// swift-tools-version: 5.9
let package = Package(
    name: "MyEmbedded",
    platforms: [
        .custom("embedded", versionString: "0.0.1"),
    ],
    targets: [
        .executableTarget(
            name: "MyEmbedded",
            swiftSettings: [
                .unsafeFlags(["-enable-experimental-feature", "Embedded"]),
            ]
        ),
    ]
)
```

## Build command (headless / CI)

Embedded Swift always uses headless build; the Xcode IDE does not support Embedded
Swift builds through the standard scheme/destination flow.

```bash
# Cross-compile for a bare-metal ARM target (example)
/opt/homebrew/bin/bash scripts/build-embedded.sh
```

The `build-embedded.sh` script (in the embedded archetype) contains the cross-compilation
flags. Never run the embedded build through MCP — the IDE cannot resolve the Embedded
module for host or simulator runs.

## Restrictions

| Feature | Status in Embedded Swift |
|---|---|
| Foundation | Unavailable |
| Playgrounds | Unavailable (`import Playgrounds` unsupported) |
| Standard Library subset | Restricted — no `Array`, `Dictionary`, `String` heap allocation |
| `~Copyable` types | Supported and preferred |
| Concurrency (`async`/`await`) | Not available in bare-metal embedded mode |
| Reflection | Unavailable |
| Dynamic dispatch | Severely restricted; prefer value types |

## `swiftSettings` reference

```swift
swiftSettings: [
    // Enable Embedded Swift mode (required)
    .unsafeFlags(["-enable-experimental-feature", "Embedded"]),
    // Optional: target a specific architecture
    .unsafeFlags(["-target", "armv7em-none-none-eabi"]),
    // Optional: disable standard library default allocator
    .unsafeFlags(["-Xfrontend", "-disable-reflection-metadata"]),
]
```

`unsafeFlags` is required for Embedded Swift because the `-enable-experimental-feature`
flag is not yet a stable `SwiftSetting`. This is a deliberate exception to the
`coding-standards` no-`unsafeFlags` rule — it is documented in
`project-create/references/canonical-layouts.md`.

## Known gap: Xcode IDE Embedded support

As of Xcode 27, the Xcode IDE does not resolve the Embedded Swift module for scheme-based
builds. Running an Embedded target through the IDE results in a module-not-found error.
Embedded targets must be built with the cross-compilation script. Record this as a known
gap in any `project-distribute` or `xcode-build-expert` usage if a user attempts to use
`BuildProject` MCP for an Embedded target.
