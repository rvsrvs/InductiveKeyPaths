# Design: `project-*` Skill Family

**Date:** 2026-08-06  
**Status:** Approved — ready for plan-create  
**Approach:** B — Two-track (SPM for packages, Tuist for apps)

---

## Problem statement

Managing Swift projects across archetypes (macro, library, embedded, SwiftUI app) requires
holding a significant mental model: how `.xcodeproj`, `.xcworkspace`, `Package.swift`,
`Project.swift`, targets, schemes, playgrounds, and colocated packages fit together in a
folder hierarchy. Xcode 27 changed the playground model (inline `#Playground` macro,
replacing standalone `.playground` files). Tuist is the right project generator for apps but
its DSL has been a cognitive burden. This skill family externalizes that model.

---

## Design approach

**Two tracks, detected automatically:**

| Detection | Track | Toolchain |
|---|---|---|
| `Package.swift` at root, no `Project.swift` | Package | `swift package` subcommands |
| `Project.swift` at root | App/Tuist | `tuist` + `swift package` for deps |
| Both present | Hybrid | App track; Package track for `Packages/` members |

Canonical layouts are the **house default** for new projects. When editing existing projects,
the skills infer local conventions and do not enforce the canonical layout.

---

## Skill family

Four skills:

| Skill | Purpose |
|---|---|
| `project-create` | Scaffold a new project from an archetype |
| `project-add` | Add a target, dependency, or playground to an existing project |
| `project-review` | Audit project structure against canonical layout |
| `project-distribute` | Build XCFramework + distributable package for binary distribution |

---

## Archetypes

| Archetype | Track | Notes |
|---|---|---|
| `macro` | Package | Primary archetype; multi-target SPM structure |
| `library` | Package | Single or multi-platform |
| `embedded` | Package | Embedded Swift; special swiftSettings; no Playgrounds |
| `plugin` | Package | Build tool or command plugin |
| `swiftui-app` | App/Tuist | Single app target |
| `swiftui-app-with-packages` | App/Tuist | App + colocated local packages in `Packages/` |

---

## Canonical folder layouts

### Package track — `macro`

```text
MyMacro/
├── Package.swift                   # swift-tools-version: 6.0+
├── Sources/
│   ├── MyMacro/                    # Public API — declares @freestanding / @attached
│   ├── MyMacroImpl/                # @CompilerPlugin — imports SwiftSyntaxMacros
│   │   └── Plugin.swift            # @main struct conforming to CompilerPlugin
│   ├── MyMacroClient/              # Dev executable — usage examples
│   └── Playgrounds/                # .swift files with #Playground { } (Xcode 27)
│       └── Examples.swift
├── Tests/
│   └── MyMacroTests/               # Uses MacroTesting / swift-snapshot-testing
└── .gitignore
```

**Package.swift target structure:**

- `.macro(name: "MyMacroImpl", dependencies: [SwiftSyntax, SwiftSyntaxMacros, SwiftCompilerPlugin])` — exempt from coding-standards
- `.target(name: "MyMacro", dependencies: ["MyMacroImpl"])` — public library product
- `.executableTarget(name: "MyMacroClient", dependencies: ["MyMacro"])` — no product; dev only
- `.target(name: "Playgrounds", dependencies: ["MyMacro"])` — no product; dev only
- `.testTarget(name: "MyMacroTests", dependencies: ["MyMacro"])`

**Naming convention:** `<Name>` / `<Name>Impl` / `<Name>Client` / `<Name>Tests`

---

### Package track — `library`

```text
MyLibrary/
├── Package.swift
├── Sources/
│   └── MyLibrary/
├── Tests/
│   └── MyLibraryTests/
└── Playgrounds/                    # Optional; omit if no dev examples needed
    └── Examples.swift
```

Platform-conditional implementations use separate named targets in `Sources/`, not
`#if os(...)` inside a single target — this is the enforced opinion.

---

### Package track — `embedded`

```text
MyEmbedded/
├── Package.swift                   # .custom("embedded", versionString: "0.0.1")
├── Sources/
│   └── MyEmbedded/
│       └── Main.swift              # @main; no Foundation; ~Copyable-first
├── Tests/                          # Host-only; no on-device test runner
│   └── MyEmbeddedTests/
└── scripts/
    └── build-embedded.sh           # Cross-compilation invocation (brew bash 5)
```

`swiftSettings` for embedded:

```swift
.unsafeFlags(["-enable-experimental-feature", "Embedded"])
```

No `Playgrounds/` target — `import Playgrounds` unavailable for embedded targets.

---

### Package track — `plugin`

```text
MyPlugin/
├── Package.swift
├── Sources/
│   └── MyPlugin/
│       └── Plugin.swift            # @main conforming to BuildToolPlugin / CommandPlugin
└── Tests/
    └── MyPluginTests/              # Integration tests via process invocation
```

---

### App track — `swiftui-app` (Tuist)

```text
MyApp/
├── Project.swift                   # Tuist manifest — source of truth for targets/schemes
├── Tuist.swift                     # Repo-root Tuist config (replaces deprecated Tuist/Config.swift)
├── Tuist/
│   └── Package.swift               # External (remote) SPM dependencies only
├── App/
│   └── Sources/
│       ├── MyApp.swift             # @main App struct
│       └── ContentView.swift
├── AppTests/
│   └── Sources/
└── .gitignore                      # *.xcodeproj, *.xcworkspace, Derived/, .build/, Tuist/.build/
```

The `.xcworkspace`, `.xcodeproj`, and `Derived/` are generated by `tuist generate` and
**never committed** — they are ephemeral build artifacts; `Project.swift`, `Tuist.swift`, and
`Tuist/Package.swift` are the source of truth. (`Tuist/Config.swift` is deprecated on Tuist
4.203 — it still generates but emits a rename-to-`Tuist.swift` warning.)

---

### App track — `swiftui-app-with-packages` (Tuist + colocated SPM)

```text
MyApp/
├── Project.swift                   # Declares Packages/ members via packages: [.local(path:)]
├── Tuist.swift                     # Repo-root Tuist config
├── Tuist/
│   └── Package.swift               # External (remote) dependencies only
├── App/
│   └── Sources/
├── AppTests/
├── Packages/                       # Colocated local SPM packages
│   ├── MyFeature/
│   │   ├── Package.swift           # library archetype layout
│   │   ├── Sources/MyFeature/
│   │   └── Tests/MyFeatureTests/
│   └── MyCore/
│       ├── Package.swift
│       ├── Sources/MyCore/
│       └── Tests/MyCoreTests/
└── .gitignore
```

**Colocated-package wiring (verified Tuist 4.203 / Swift 6.4 / Xcode 27).** Each colocated
package is declared in `Project.swift`'s top-level `packages:` array as
`.local(path: "Packages/<N>")` and wired into a target with `.package(product: "<N>")`. Local
packages are **not** listed in `Tuist/Package.swift` and do **not** need `tuist install`.

- `.project(target:path:)` aimed at an SPM package **fails** `tuist generate`
  (`Project.swift not found at path .../Packages/<N>`) — that API is for Tuist sub-projects.
- A colocated `Packages/<N>` placed in `Tuist/Package.swift` as `.package(path:)` **fails**
  `tuist install` (`no Package.swift in <repo-root>`).

External libraries (separate remote repos, pinned by version) go in `Tuist/Package.swift` as
`.package(url:, from:)` and are referenced with `.external(name:)` (requires `tuist install`).
They never live in `Packages/`. A local sibling-repo package uses the same local mechanism as
colocated ones: `packages: [.local(path: "../<Repo>")]` + `.package(product:)`.

---

## Playground placement (Xcode 27)

Xcode 27 replaces standalone `.playground` files with the `#Playground` macro.
Files containing `#Playground { }` blocks require `import Playgrounds`.

| Context | Location | Format |
|---|---|---|
| Macro/library package | `Sources/Playgrounds/` (dedicated target, no product) | `.swift` with `#Playground { }` |
| App target | `App/Sources/Playgrounds/` (source group, not a separate target) | `.swift` with `#Playground { }` |
| Colocated package | `Packages/<Name>/Sources/Playgrounds/` | same |
| Embedded | Not supported | — |

---

## Skill specifications

### `project-create`

**Invocation:**

```text
/project-create macro MyMacro --platforms macos ios
/project-create library MyLib --platforms macos ios watchos tvos visionos
/project-create embedded MyEmbedded
/project-create plugin MyPlugin
/project-create swiftui-app MyApp --platforms ios macos
/project-create swiftui-app-with-packages MyApp --platforms ios
```

**Steps:**

1. Validate: current directory does not already contain `Package.swift` or `Project.swift` (no clobber)
2. Scaffold canonical folder layout for the archetype
3. Package track: `swift package init`, then edit `Package.swift` using `swift package add-target` / `add-dependency` where possible; direct edit for structures SPM subcommands cannot express (macro multi-target, Playgrounds dev-only target)
4. App track: **do not run `tuist init`** (on Tuist 4.203 it is an interactive wizard taking only `--path` — it hangs a headless agent). Write the manifests by hand: `Tuist.swift` at the repo root, `Project.swift` (colocated packages via `packages: [.local(path:)]` + `.package(product:)`), and `Tuist/Package.swift` (external/remote deps only). Run `tuist install` only if there are external deps; then prove with `tuist generate`
5. Write `.gitignore` appropriate to track
6. Emit next-steps summary: how to open in Xcode, first `project-add` command to try, what to commit

---

### `project-add`

**Invocation:**

```text
/project-add target --type macro --name MyNewMacro
/project-add target --type test
/project-add target --type playground
/project-add dependency --url <url> --from <version>
/project-add dependency --local ../MyOtherPackage
/project-add playground --name Examples
```

**Steps:**

1. Detect track (presence of `Package.swift` / `Project.swift`)
2. Infer existing conventions from actual folder structure — do not assume canonical
3. Route to tool:
   - Package track: `swift package add-target`, `add-dependency`, `add-setting`, `add-target-dependency`; fall back to direct `Package.swift` edit only when SPM subcommands cannot express the change
   - App track: local package (colocated or sibling) → `Project.swift` top-level `packages:` as `.local(path:)` + target `.package(product:)`; remote dep → `Tuist/Package.swift` `.package(url:, from:)` + target `.external(name:)`. Never `.project(target:path:)` for an SPM package; never a `Packages/<N>` in `Tuist/Package.swift`
4. `playground` type: create `.swift` file with `import Playgrounds` stub + `#Playground { }` block in correct location; add to target or source group
5. `local` dependency: write relative path in `Package.swift` (Package track); or (App track) add `.local(path:)` to `Project.swift`'s `packages:` and reference the product with `.package(product:)`
6. `package` op (App track only): scaffold a new colocated `Packages/<N>/` (library layout incl. `Tests/`), declare it via `.local(path: "Packages/<N>")`, wire it with `.package(product: "<N>")`, and prove `tuist generate`

**Scope boundary:** additive only. Renaming and removing targets are out of scope.

---

### `project-review`

**Invocation:**

```text
/project-review
/project-review --strict
```

**Checks (Package track):**

- Folder structure against canonical layout — deviations are warnings; `--strict` promotes to errors
- `Package.swift` hygiene:
  - Missing `platforms` declaration
  - `MyMacroImpl` or `Playgrounds` accidentally listed as a product
  - `swift-tools-version` too low for features in use (macros: 5.9+; traits: 6.0+)
  - `unsafeFlags` on a non-embedded target (makes package ineligible as dependency)
  - Missing test target for any source target
- Delegates code quality to `package-standards-review` (optional, at user request)
- Runs `swift-project-rules` AST lint under `--strict`

**Checks (App track):** (colocated-package wiring is verified against Tuist 4.203 —
`Project.swift` `packages: [.local(path:)]` + target `.package(product:)`)

- **A1** — every `Packages/<N>` (dir with a `Package.swift`) is declared in `Project.swift`'s `packages:` as `.local(path: "Packages/<N>")` **and** referenced by some target via `.package(product: "<N>")`. Missing/half-wired → error
- **A2** — no colocated package wired by a broken mechanism: neither `.project(target:path:)` in `Project.swift` (fails `tuist generate`) nor a `Packages/<N>` `.package(path:)` in `Tuist/Package.swift` (fails `tuist install`). Colocated packages belong in `Project.swift` via `.local(path:)`, never in `Tuist/Package.swift`
- **A3** — test scheme exists for the app target
- **A4** — generated files not committed (`.xcodeproj`, `.xcworkspace`, `Derived/`, `Tuist/.build/`); deprecated `Tuist/Config.swift` flagged (migrate to `Tuist.swift`)

---

### `project-distribute`

**Invocation:**

```text
/project-distribute --platforms macos ios
/project-distribute --all-platforms
```

Package track only (`macro` and `library` archetypes). Errors if called on App track.

**Steps:**

1. Verify archetype from `Package.swift`
2. For each platform/SDK pair: invoke `BuildProject` MCP with `xcodebuild archive`
3. Assemble XCFramework: `xcodebuild -create-xcframework`
4. Compute checksum: `swift package compute-checksum`
5. Generate companion `Package.swift` snippet with:
   - `.binaryTarget(name:url:checksum:)` for hosting (placeholder URL)
   - `.binaryTarget(name:path:)` for local testing before upload
6. Emit: XCFramework path, checksum, `Package.swift` snippet, next steps for hosting

**Known gap — macro binary distribution:** The `MyMacroImpl` compiler plugin must be
distributed as a host-platform binary separately from the library XCFramework. `project-distribute`
flags this requirement and generates host-platform archives, but the CI/GitHub Actions workflow
to publish them is out of scope for v1. A `// TODO:` comment is emitted in the generated
`Package.swift` identifying the plugin binary target that must be added manually.

---

## Integration with existing skills

| Skill | Role |
|---|---|
| `package-standards-review` | `project-review` can delegate code quality after structure check |
| `swift-project-rules` | `project-review --strict` runs AST lint |
| `coding-standards` | `MyMacroImpl` coding-standards exemption carried forward; no rule duplication |
| `BuildProject` MCP | `project-distribute` uses it for `xcodebuild archive` invocations |
| `xcode-integration:swiftui-specialist` | SwiftUI `#Preview` setup deferred to that skill |

---

## Reference documents (per-skill `references/` directories)

Each skill carries a `references/` subdirectory with concise cards — no duplication of Apple
docs, pointers only:

- `package-swift-target-types.md` — target factory methods and when to use each
- `tuist-project-swift-dsl.md` — Tuist `Project.swift` DSL quick reference for app archetypes
- `xcode27-playground-placement.md` — `#Playground` macro rules and platform restrictions
- `canonical-layouts.md` — the folder tree tables from this document
- `platform-deployment-minimums.md` — minimum deployment targets by SDK and platform

---

## v1 scope constraints

**Out of scope:**

- Renaming or removing existing targets
- Migrating existing `.xcodeproj` to Tuist (`tuist migration` is a future skill)
- Hosting infrastructure for binary XCFramework distribution
- Macro compiler-plugin CI pipeline for binary distribution
- Xcode Cloud workflow configuration
- watchOS/tvOS companion apps as distinct app archetypes (supported as `--platforms` flags only)
- Multi-repo workspace setups

**Deferred to future skills/versions:**

- `project-migrate` — convert bare `.xcodeproj` to Tuist
- `project-distribute-ci` — GitHub Actions workflow for XCFramework hosting
- `project-rename` / `project-remove-target`
