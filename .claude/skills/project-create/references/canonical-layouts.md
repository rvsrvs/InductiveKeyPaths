# Canonical Folder Layouts

Canonical layouts are the house default for **new projects** scaffolded with `project-create`.
When editing existing projects (`project-add`, `project-review`), infer local conventions from
the actual folder structure — do not enforce the canonical layout.

---

## Package track — `macro`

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

### Package.swift target structure

- `.macro(name: "MyMacroImpl", dependencies: [SwiftSyntax, SwiftSyntaxMacros, SwiftCompilerPlugin])`
  — exempt from coding-standards
- `.target(name: "MyMacro", dependencies: ["MyMacroImpl"])` — public library product
- `.executableTarget(name: "MyMacroClient", dependencies: ["MyMacro"])` — no product; dev only
- `.target(name: "Playgrounds", dependencies: ["MyMacro"])` — no product; dev only
- `.testTarget(name: "MyMacroTests", dependencies: ["MyMacro"])`

**Naming convention:** `<Name>` / `<Name>Impl` / `<Name>Client` / `<Name>Tests`

---

## Package track — `library`

```text
MyLibrary/
├── Package.swift
├── Sources/
│   └── MyLibrary/
├── Tests/
│   └── MyLibraryTests/
└── Playgrounds/                    # Optional — omit if no dev examples needed
    └── Examples.swift
```

Platform-conditional implementations use separate named targets in `Sources/`, not
`#if os(...)` inside a single target — this is the enforced convention.

---

## Package track — `embedded`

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

No `Playgrounds/` target — `import Playgrounds` is unavailable for embedded targets.

> **Embedded build reality (verified Tuist 4.203 / Xcode 27).** `swift build` on the **default
> Xcode toolchain fails** for an embedded target — that toolchain ships **no embedded stdlib**
> (`unable to load standard library for target …`). Embedded requires a toolchain that carries
> `usr/lib/swift/embedded/` (e.g. a Swift.org dev snapshot, symlinked as
> `/Library/Developer/Toolchains/swift-latest.xctoolchain`) **and** a bare-metal Mach-O triple
> such as `arm64-apple-none-macho`. That is why embedded ships a `scripts/build-embedded.sh`
> rather than relying on `swift build`. Verified-working smoke compile:
>
> ```bash
> SWIFTC=/Library/Developer/Toolchains/swift-latest.xctoolchain/usr/bin/swiftc
> "$SWIFTC" -target arm64-apple-none-macho \
>   -enable-experimental-feature Embedded -wmo -parse-as-library \
>   -c Sources/MyEmbedded/Main.swift -o build/Main.o
> ```
>
> Valid embedded triples the snapshot lists include `arm64-apple-none-macho`,
> `arm64e-apple-none-macho`, `armv7em-none-none-eabi`, `riscv32-none-none-eabi`,
> `wasm32-unknown-none-wasm`, etc. `arm64-apple-none` (no `-macho`) is **not** valid.

---

## Package track — `plugin`

```text
MyPlugin/
├── Package.swift
├── Plugins/                        # NOT Sources/ — SwiftPM warns if plugin sources sit elsewhere
│   └── MyPlugin/
│       └── Plugin.swift            # @main conforming to BuildToolPlugin / CommandPlugin
└── Tests/
    └── MyPluginTests/              # Integration tests via process invocation
```

> **Verified (Xcode 27):** placing plugin sources under `Sources/MyPlugin/` builds but emits
> `Source files for target MyPlugin should be located under 'Plugins/MyPlugin'`. Under the
> zero-warnings house rule, use `Plugins/MyPlugin/` and let SwiftPM find it by convention (no
> explicit `path:` needed).

---

## App track — `swiftui-app` (Tuist)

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
**never committed** — they are ephemeral build artifacts. `Project.swift`, `Tuist.swift`, and
`Tuist/Package.swift` are the source of truth.

> **B2:** `Tuist/Config.swift` is deprecated on Tuist 4.203 (still generates, emits a rename
> warning). New projects place `Tuist.swift` at the repo root; migrate existing ones.

---

## App track — `swiftui-app-with-packages` (Tuist + colocated SPM)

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

**Wiring (verified Tuist 4.203):** each colocated package is declared in `Project.swift`'s
top-level `packages:` array as `.local(path: "Packages/<N>")` and wired into the app target
with `.package(product: "<N>")`. Local packages are **not** listed in `Tuist/Package.swift`
and do **not** require `tuist install`. See
`tuist-project-swift-dsl.md` → "Dependency mechanisms".

External libraries (developed in separate remote repos, pinned by version) go in
`Tuist/Package.swift` as `.package(url:, from:)` and are referenced with `.external(name:)`.
They **never** live in `Packages/`.

---

## Summary table

| Archetype | Track | Playgrounds | Test target | Special notes |
|---|---|---|---|---|
| `macro` | Package | Yes (`Sources/Playgrounds/`) | `MyMacroTests` | Multi-target; `MyMacroImpl` coding-standards exempt |
| `library` | Package | Optional (`Playgrounds/` root) | `MyLibraryTests` | Platform variants as separate targets |
| `embedded` | Package | No | `MyEmbeddedTests` (host-only) | `unsafeFlags`; `~Copyable`-first |
| `plugin` | Package | No | `MyPluginTests` | `BuildToolPlugin` or `CommandPlugin` |
| `swiftui-app` | App / Tuist | `App/Sources/Playgrounds/` | `AppTests` | `.xcworkspace` ephemeral |
| `swiftui-app-with-packages` | App / Tuist | `App/Sources/Playgrounds/` | `AppTests` | Colocated pkgs in `Packages/`; external in `Tuist/Package.swift` |
