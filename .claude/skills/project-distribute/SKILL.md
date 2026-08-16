---
name: project-distribute
description: This skill should be used when the user asks to build an XCFramework, prepare a Swift package for binary distribution, compute a package checksum, or generate a Package.swift binary target snippet for hosting a library release.
metadata:
  tier: pack
  pack: swift
  invocation: explicit
---

# project-distribute

Build an XCFramework from a Package-track project, compute its checksum, and emit a
companion `Package.swift` snippet for binary distribution. Package track only — errors if
called on an App/Tuist track project.

## Invocation

```text
/swift:project-distribute --platforms macos ios
/swift:project-distribute --all-platforms
```

Arguments:

- `--platforms` — space-separated Apple platform slugs to archive: `macos`, `ios`, `watchos`,
  `tvos`, `visionos`, `maccatalyst`. At least one required unless `--all-platforms` is passed.
- `--all-platforms` — archive all platforms declared in `Package.swift` `platforms:`.

## Package-track-only gate

```bash
if [[ -f Project.swift && ! -f Package.swift ]]; then
  echo "ERROR: project-distribute requires a Package-track project (Package.swift)."
  echo "App/Tuist-track projects (Project.swift only) are not supported."
  exit 1
fi
if [[ ! -f Package.swift ]]; then
  echo "ERROR: No Package.swift found. Run from the package root."
  exit 1
fi
```

Stop and report if no `Package.swift` is present, or if only `Project.swift` is present.

## Step 1 — Verify archetype

Read `Package.swift` to identify the archetype:

- **Macro archetype:** package defines a `.macro(...)` target. Emit the compiler-plugin
  known-gap warning immediately (see Known Gap section below).
- **Library archetype:** package defines only `.target(...)`, `.testTarget(...)`, and optionally
  `.executableTarget(...)` (client/playground pattern) with no `.macro(...)` target.
- **Other archetypes (embedded, plugin):** stop and report — binary XCFramework distribution
  is not applicable to embedded or plugin targets.

```bash
if grep -q '\.macro(' Package.swift; then
  ARCHETYPE="macro"
elif grep -q '\.plugin(' Package.swift; then
  echo "ERROR: project-distribute does not support plugin archetypes."
  exit 1
fi
```

State the identified archetype before proceeding.

## Step 2 — Archive per platform/SDK

**Build-tool selection (degrade gracefully).** If a `BuildProject` MCP tool is available in the
current session, use it for every archive/create step below — some repos gate raw `xcodebuild`
behind a `block-raw-build.sh` hook, and `BuildProject` is the sanctioned path there. If
`BuildProject` is **not** available (the portable default — this pack assumes no project-local
infra), run the equivalent **`xcodebuild`** commands directly. The parameters are identical; only
the invocation differs.

For each requested platform, run the `xcodebuild archive` action (via `BuildProject` if present,
else `xcodebuild` directly) with:

```text
action: xcodebuild archive
-scheme <LibraryName>
-destination generic/platform=<Platform>
-archivePath build/archives/<Platform>.xcarchive
SKIP_INSTALL=NO
BUILD_LIBRARY_FOR_DISTRIBUTION=YES
```

Platform destination strings:

| `--platforms` slug | `-destination` value |
|---|---|
| `macos` | `generic/platform=macOS` |
| `ios` | `generic/platform=iOS` |
| `watchos` | `generic/platform=watchOS` |
| `tvos` | `generic/platform=tvOS` |
| `visionos` | `generic/platform=visionOS` |
| `maccatalyst` | `generic/platform=macOS,variant=Mac Catalyst` |

Archive the **macro archetype** host target (the library product, not `MacroImpl`) for all
requested platforms. The compiler plugin is host-only; see the Known Gap section.

## Step 3 — Assemble XCFramework

After all per-platform archives complete, run the `-create-xcframework` action (via
`BuildProject` MCP if present, else `xcodebuild` directly — see Step 2's build-tool note):

```text
action: xcodebuild -create-xcframework
-framework build/archives/<Platform>.xcarchive/Products/Library/Frameworks/<LibraryName>.framework
  [... one -framework flag per archived platform ...]
-output build/<LibraryName>.xcframework
```

Verify the `.xcframework` was created at `build/<LibraryName>.xcframework` before proceeding.

## Step 4 — Compute checksum

Run `swift package compute-checksum` on the produced XCFramework (zip it first):

```bash
cd build && zip -r "<LibraryName>.xcframework.zip" "<LibraryName>.xcframework"
swift package compute-checksum "<LibraryName>.xcframework.zip"
```

Capture the output SHA-256 checksum string. It is required for the `.binaryTarget(name:url:checksum:)`
snippet.

## Step 5 — Emit Package.swift snippet

Generate two `Package.swift` binary target forms.

### Remote hosting form

For use after the `.xcframework.zip` has been uploaded to a hosting URL (GitHub Release,
CDN, etc.):

```swift
// Remote binary target — use after uploading to a hosting URL
.binaryTarget(
    name: "<LibraryName>",
    url: "https://<hosting-url>/<LibraryName>.xcframework.zip",
    checksum: "<sha256-checksum>"
)
```

Replace `<hosting-url>` with the actual URL after upload. Add this target to `targets:` and
add a product entry referencing it.

### Local testing form

For validating the XCFramework before upload:

```swift
// Local binary target — replace with remote form before publishing
.binaryTarget(
    name: "<LibraryName>",
    path: "build/<LibraryName>.xcframework"
)
```

Both forms must be emitted so the consumer can test locally before committing to a hosting URL.

### Macro archetype additional snippet

For a macro archetype, emit the `// TODO:` compiler plugin placeholder alongside the library
snippet:

```swift
// Remote binary target — library XCFramework
.binaryTarget(
    name: "<LibraryName>",
    url: "https://<hosting-url>/<LibraryName>.xcframework.zip",
    checksum: "<sha256-checksum>"
)

// TODO: Add compiler plugin binary target for <LibraryName>Impl
// The @CompilerPlugin module must be distributed as a host-platform binary separately.
// Binary distribution of Swift compiler plugins requires a macOS-only .xcframework
// built from the <LibraryName>Impl target and a separate artifact upload step.
// This is not generated by project-distribute v1 — see Known Gap section in
// .claude/skills/project-distribute/SKILL.md.
```

## Step 6 — Emit next steps

Print a structured summary:

```text
## project-distribute — <LibraryName>

### XCFramework
Path: build/<LibraryName>.xcframework
Checksum: <sha256>

### Package.swift snippet (remote)
<snippet>

### Package.swift snippet (local test)
<snippet>

### Next steps
1. Upload build/<LibraryName>.xcframework.zip to your hosting URL (GitHub Release, CDN, etc.)
2. Replace <hosting-url> in the remote snippet with the actual URL
3. Add the .binaryTarget and .product to your distribution Package.swift
4. Test the local form first: add the local snippet to a consumer Package.swift and run swift build
```

For macro archetypes, add:

```text
5. KNOWN GAP: The <LibraryName>Impl compiler plugin binary target must be added manually.
   See the TODO comment in the emitted snippet above.
```

## Known gap — macro compiler-plugin binary distribution

The `<Name>Impl` module is a `@CompilerPlugin` host-platform binary. It must be distributed
as a separate host-only (macOS) `.xcframework` alongside the library XCFramework.

**What `project-distribute` does for macro archetypes:**

- Archives the library product (`<Name>`) for all requested platforms normally.
- Generates host-platform (`macos`) archives for `<Name>Impl` (the `@CompilerPlugin` target).
- Emits a `// TODO:` placeholder in the generated `Package.swift` snippet identifying the
  plugin binary target that must be added manually.

**What is out of scope for v1:**

- Uploading or hosting the plugin binary.
- The CI/GitHub Actions workflow that automates plugin binary upload on release.
- Generating a complete, ready-to-publish distribution `Package.swift` (the plugin target
  entry requires a manually confirmed URL).

This gap is tracked in the plan Non-Goals section of
`plans/2026-08-06-project-and-expert-skill-suite.md`.

## Scope boundary

This skill is **Package track only** and applies to `macro` and `library` archetypes.

Explicitly out of scope:

- App/Tuist track projects (error on detection)
- `embedded` and `plugin` archetypes (not distributable as XCFramework)
- Uploading to a CDN or creating a GitHub Release (hosting infrastructure)
- Generating the CI workflow for automated distribution (`project-distribute-ci` — future plan)
- Renaming or modifying the package's source targets

---

`assets/graph.mmd` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.
