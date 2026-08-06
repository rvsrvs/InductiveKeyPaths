# Archiving and XCFramework Assembly

## Preferred path: `project-distribute` skill

For XCFramework creation, use the `project-distribute` skill. It orchestrates the full
archive → assemble → checksum → Package.swift snippet pipeline and routes archive invocations
through `BuildProject` MCP when the IDE is running.

This reference documents the underlying `xcodebuild` commands for headless / CI contexts
where `project-distribute` is not applicable.

---

## Step 1 — Archive per platform

Archive the scheme for each target platform using a **generic destination**.

```bash
# iOS device slice
xcodebuild archive \
  -workspace MyApp.xcworkspace \
  -scheme MyLibrary \
  -destination 'generic/platform=iOS' \
  -archivePath build/MyLibrary-iOS.xcarchive \
  SKIP_INSTALL=NO \
  BUILD_LIBRARY_FOR_DISTRIBUTION=YES

# iOS Simulator slice
xcodebuild archive \
  -workspace MyApp.xcworkspace \
  -scheme MyLibrary \
  -destination 'generic/platform=iOS Simulator' \
  -archivePath build/MyLibrary-iOS-Simulator.xcarchive \
  SKIP_INSTALL=NO \
  BUILD_LIBRARY_FOR_DISTRIBUTION=YES

# macOS slice (for mac-catalyst or native macOS)
xcodebuild archive \
  -workspace MyApp.xcworkspace \
  -scheme MyLibrary \
  -destination 'generic/platform=macOS' \
  -archivePath build/MyLibrary-macOS.xcarchive \
  SKIP_INSTALL=NO \
  BUILD_LIBRARY_FOR_DISTRIBUTION=YES
```

**Required build settings:**

| Setting | Value | Purpose |
|---|---|---|
| `SKIP_INSTALL` | `NO` | Copies products into the archive's `Products/` folder |
| `BUILD_LIBRARY_FOR_DISTRIBUTION` | `YES` | Emits `.swiftinterface` files (required for ABI-stable distribution) |

## Step 2 — Assemble XCFramework

```bash
xcodebuild -create-xcframework \
  -framework build/MyLibrary-iOS.xcarchive/Products/Library/Frameworks/MyLibrary.framework \
  -framework build/MyLibrary-iOS-Simulator.xcarchive/Products/Library/Frameworks/MyLibrary.framework \
  -framework build/MyLibrary-macOS.xcarchive/Products/Library/Frameworks/MyLibrary.framework \
  -output build/MyLibrary.xcframework
```

## Step 3 — Zip and compute checksum

```bash
cd build
zip -r MyLibrary.xcframework.zip MyLibrary.xcframework
swift package compute-checksum MyLibrary.xcframework.zip
```

The checksum is the SHA-256 of the zip file. Use it in the `.binaryTarget` declaration.

## Step 4 — Package.swift binary target snippet

```swift
// Remote hosting
.binaryTarget(
    name: "MyLibrary",
    url: "https://example.com/releases/MyLibrary-1.0.0.xcframework.zip",
    checksum: "<sha256 from swift package compute-checksum>"
)

// Local testing (relative path — for development only)
.binaryTarget(
    name: "MyLibrary",
    path: "./build/MyLibrary.xcframework"
)
```

## Known gaps

- **Macro compiler-plugin binary distribution:** `xcodebuild archive` can produce the
  host-platform binary for the `@CompilerPlugin` implementation target, but Swift Package
  Manager does not currently provide a supported mechanism for distributing compiler
  plugins as binary targets. Generate host-platform archives and include a `// TODO:`
  in the `Package.swift` snippet at the plugin entry point. See `project-distribute`
  SKILL.md for the full known-gap description.

## `.xcarchive` structure reference

```text
MyLibrary.xcarchive/
├── Info.plist
├── Products/
│   └── Library/
│       └── Frameworks/
│           └── MyLibrary.framework/
└── dSYMs/
    └── MyLibrary.framework.dSYM/
```
