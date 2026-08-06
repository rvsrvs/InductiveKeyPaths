# Apple Platform SDK Matrix

## SDK availability by platform

Each Xcode release bundles SDKs for all Apple platforms supported in that release.

| Platform | SDK name | Xcode command-line SDK name |
|---|---|---|
| macOS | macOS | `macosx` |
| iOS (device) | iOS | `iphoneos` |
| iOS (simulator) | iOS Simulator | `iphonesimulator` |
| watchOS | watchOS | `watchos` |
| watchOS (simulator) | watchOS Simulator | `watchsimulator` |
| tvOS | tvOS | `appletvos` |
| tvOS (simulator) | tvOS Simulator | `appletvsimulator` |
| visionOS | visionOS | `xros` |
| visionOS (simulator) | visionOS Simulator | `xrsimulator` |

List installed SDKs:

```bash
xcodebuild -showsdks
```

## Swift availability by Xcode version

| Xcode | Bundled Swift | Key language features |
|---|---|---|
| Xcode 15 | Swift 5.9 | Macros (`@freestanding`, `@attached`), `~Copyable` |
| Xcode 16 | Swift 6.0 | Complete concurrency checking, `~Escapable` |
| Xcode 16.3+ | Swift 6.2 | `@lifetime` experimental, `Span`/`MutableSpan` |
| Xcode 27 | Swift 6.2+ | `#Playground` macro, latest stdlib updates |

## Platform build SDK flag

Override the SDK for a single invocation:

```bash
xcodebuild build -sdk iphoneos ONLY_ACTIVE_ARCH=NO
xcodebuild build -sdk iphonesimulator ONLY_ACTIVE_ARCH=NO
```

`ONLY_ACTIVE_ARCH=NO` builds all architectures in the SDK, not just the active
simulator/device architecture. Required for lipo operations and XCFramework assembly.

## Architecture identifiers

| Platform | Architectures |
|---|---|
| macOS (Apple Silicon) | `arm64` |
| macOS (Intel) | `x86_64` |
| iOS device | `arm64` |
| iOS Simulator (Apple Silicon host) | `arm64` |
| iOS Simulator (Intel host) | `x86_64` |

For XCFramework assembly, `BUILD_LIBRARY_FOR_DISTRIBUTION=YES` ensures the framework
contains `.swiftinterface` files for each architecture slice.
