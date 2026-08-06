# Platform Deployment Minimums

Minimum supported deployment targets for Swift projects. Declare platforms in `Package.swift`
or `Project.swift`; do not assume a default — always specify explicitly.

---

## Recommended minimums (as of 2026)

| Platform | Minimum | Enum value (`PackageDescription`) | Notes |
|---|---|---|---|
| macOS | 14.0 | `.macOS(.v14)` | macOS Sonoma; Swift 5.9 / Observation |
| iOS | 17.0 | `.iOS(.v17)` | iOS 17; SwiftData, Observation |
| watchOS | 10.0 | `.watchOS(.v10)` | watchOS 10 |
| tvOS | 17.0 | `.tvOS(.v17)` | tvOS 17 |
| visionOS | 1.0 | `.visionOS(.v1)` | visionOS 1 |

For macros (swift-tools-version 5.9+), the minimum is macOS 13 / iOS 16 due to the
SwiftSyntax dependency. Prefer the recommended minimums above when the project does not
have backward-compatibility requirements.

---

## Tuist `deploymentTargets` values

```swift
.iOS("17.0")
.macOS("14.0")
.watchOS("10.0")
.tvOS("17.0")
.visionOS("1.0")
.multiplatform(iOS: "17.0", macOS: "14.0")
```

---

## Embedded Swift

Embedded Swift does not use SDK-based deployment targets. The `Package.swift` uses a custom
platform declaration:

```swift
platforms: [
    .custom("embedded", versionString: "0.0.1"),
]
```

No standard platform minimum applies to embedded targets.

---

## Feature-based minimum floor table

Some APIs require a minimum SDK version higher than the recommended floor:

| API / Feature | Minimum |
|---|---|
| SwiftData | macOS 14 / iOS 17 |
| Observation framework (`@Observable`) | macOS 14 / iOS 17 |
| Swift macros (consumer side) | macOS 13 / iOS 16 |
| `~Copyable` types | macOS 14 / iOS 17 (Swift 5.9 runtime) |
| `~Escapable` types | macOS 15 / iOS 18 (Swift 6.0 runtime) |
| Swift Testing framework | macOS 14 / iOS 17 |

When a project uses any of these features, raise the deployment minimum to the floor shown
in the Feature-based minimum floor table above — do not lower it for compatibility without
understanding which features are gated.

---

## Package.swift example

```swift
// swift-tools-version: 6.0

let package = Package(
    name: "MyLibrary",
    platforms: [
        .macOS(.v14),
        .iOS(.v17),
        .watchOS(.v10),
        .tvOS(.v17),
        .visionOS(.v1),
    ],
    // ...
)
```

---

## Common mistakes

- Omitting `platforms:` — Swift Package Manager then allows any platform, which may enable
  code paths that fail on older OSes at runtime.
- Setting `watchOS` / `tvOS` minimums lower than `iOS` without verifying API availability.
- Using `platforms: []` (empty array) — treated as "no restriction" by SPM, same as omitting.
