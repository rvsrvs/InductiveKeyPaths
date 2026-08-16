---
name: project-add
description: This skill should be used when the user asks to add a target, dependency, or playground to an existing Swift project — whether it is a Package-track (Package.swift) or App-track (Project.swift) project.
metadata:
  tier: pack
  pack: swift
  invocation: explicit
---

# project-add

Add a target, dependency, or playground to an existing Swift project. Infers local
conventions from the actual project layout — does not enforce the canonical layout on
pre-existing projects. Additive only: renaming and removing targets are out of scope.

## Invocation

```text
/swift:project-add target --type library --name MyNewLib
/swift:project-add target --type executable --name MyTool
/swift:project-add target --type test --name MyLibTests
/swift:project-add target --type macro --name MyNewMacro
/swift:project-add target --type playground --name Examples
/swift:project-add package --name MyCore [--archetype library]
/swift:project-add dependency --url https://github.com/owner/repo --from 1.0.0
/swift:project-add dependency --local ../MyOtherPackage
/swift:project-add playground --name Examples
```

Arguments:

- `target --type <type>` — one of: `library`, `executable`, `test`, `macro`, `playground`
- `target --name <Name>` — PascalCase name for the new target
- `package --name <Name>` — **App/Tuist track only.** Scaffold a new colocated SPM package
  under `Packages/<Name>/` and wire it into the app. `--archetype` defaults to `library`.
- `dependency --url <url> --from <version>` — remote SPM dependency (pinned version)
- `dependency --local <path>` — local path dependency (relative)
- `playground --name <Name>` — shorthand for `target --type playground`

## Step 1 — Detect track

Identify the project track from the files present at the project root:

| Detection file | Track | Toolchain |
|---|---|---|
| `Package.swift` only | Package | `swift package` subcommands + direct edits |
| `Project.swift` only | App / Tuist | Edit `Project.swift`; `Tuist/Package.swift` for external deps |
| Both present | Hybrid | App track; Package track for `Packages/` members |

```bash
if [[ -f Package.swift && -f Project.swift ]]; then
  echo "Hybrid: App track; Package track for Packages/ members"
elif [[ -f Package.swift ]]; then
  echo "Package track"
elif [[ -f Project.swift ]]; then
  echo "App / Tuist track"
else
  echo "ERROR: No Package.swift or Project.swift found. Not in a Swift project root."
  exit 1
fi
```

If no manifest is found, stop and report — do not create one.

## Step 2 — Infer existing conventions

Do **not** assume the canonical layout on existing projects. Instead, inspect the actual
folder structure before acting:

- **Sources root:** look for `Sources/`, `App/Sources/`, or a flat layout.
- **Tests root:** look for `Tests/`, `AppTests/`, or colocated `*Tests` directories.
- **Playground location:** look for an existing `Sources/Playgrounds/` (Package track) or
  `App/Sources/Playgrounds/` (App track) to determine naming and placement convention.
- **Target naming pattern:** inspect existing targets in `Package.swift` or `Project.swift`
  to infer whether the project uses `<Name>` / `<Name>Impl` naming, `<Name>Core` /
  `<Name>Feature` naming, or another convention. Follow the established pattern.

For the App track, read `Project.swift` to determine how targets are declared (schemes,
sources globs) before adding a new one.

## Step 3 — Route to the right tool

### Package track

Prefer `swift package` subcommands; fall back to direct `Package.swift` edit only when
the subcommand cannot express the change.

| Intent | Preferred tool |
|---|---|
| Add a library / executable / test target | `swift package add-target` |
| Add a remote SPM dependency | `swift package add-dependency` |
| Add a build setting to a target | `swift package add-setting` |
| Wire a target to another target | `swift package add-target-dependency` |
| Macro target, Playgrounds target, or multi-target layout | Direct `Package.swift` edit |

**`swift package add-target` invocation:**

```bash
swift package add-target <TargetName> --type <library|executable|test|macro>
```

**`swift package add-dependency` invocation (remote):**

```bash
swift package add-dependency <url> --from <version>
```

**`swift package add-target-dependency` invocation:**

```bash
swift package add-target-dependency <DependencyName> <TargetName>
```

After any subcommand, inspect `Package.swift` to confirm the change was applied correctly.
Make follow-up edits (e.g. adding `swiftSettings`, correcting paths, marking dev-only targets
as no-product) directly in `Package.swift`.

### App / Tuist track

No `swift package` subcommands exist for the Tuist manifest — edit the manifests directly.
The dependency kind decides which manifest and which reference form (verified Tuist 4.203 —
see `../project-create/references/tuist-project-swift-dsl.md` → "Dependency mechanisms"):

| Intent | Edit | Target reference |
|---|---|---|
| New app target or source group | `Project.swift` (follow the DSL already in use) | — |
| **Colocated package** (`Packages/<N>/`) | `Project.swift` → add `.local(path: "Packages/<N>")` to top-level `packages:` | `.package(product: "<N>")` |
| **Local sibling-repo package** (`../<Repo>/`) | `Project.swift` → add `.local(path: "../<Repo>")` to top-level `packages:` | `.package(product: "<Name>")` |
| **Remote / pinned dependency** | `Tuist/Package.swift` → `.package(url:, from:)` | `.external(name: "<Name>")` |

Rules:

- Local packages (colocated **and** sibling) are declared in `Project.swift`'s top-level
  `packages:` array via `.local(path:)` — paths relative to `Project.swift`. They are **not**
  added to `Tuist/Package.swift` and do **not** require `tuist install`.
- Remote deps go in `Tuist/Package.swift` and require `tuist install` before `tuist generate`.
- **Never** use `.project(target:path:)` for an SPM package, and **never** add a
  `Packages/<N>` to `Tuist/Package.swift` as `.package(path:)` — both fail `tuist generate` /
  `tuist install` on Tuist 4.203.

After editing, prove the wiring: `tuist generate` (preceded by `tuist install` if you added a
remote dep) must succeed and produce `<Name>.xcworkspace`.

To scaffold a *new* colocated package (not just reference an existing one), use
`/swift:project-add package --name <N>` — see Step 6.

## Step 4 — `playground` type special handling

When `--type playground` or the `playground` shorthand is used:

1. **Check platform restrictions.** Embedded Swift targets do not support
   `import Playgrounds`. If the project is an embedded target, stop and report that
   playgrounds are unsupported in that context.

2. **Find the correct location** by inferring convention (Step 2):

   | Track | Inferred location |
   |---|---|
   | Package | `Sources/Playgrounds/` if that directory exists; else create it |
   | App | `App/Sources/Playgrounds/` if that directory exists; else create it |
   | Colocated package | `Packages/<Name>/Sources/Playgrounds/` |

3. **Create the `.swift` stub file:**

   ```swift
   import Playgrounds

   #Playground("<Name>") {
       // Add examples here
   }
   ```

   Replace `<Name>` with the value passed to `--name`. The file name is `<Name>.swift`.

4. **Package track:** if `Sources/Playgrounds/` is new, add a no-product target to
   `Package.swift`:

   ```swift
   .target(
       name: "Playgrounds",
       dependencies: [/* infer from existing structure */],
       path: "Sources/Playgrounds"
   )
   // No .library() or .executable() product entry — dev-only target
   ```

5. **App track:** no separate target declaration is needed. The sources glob in
   `Project.swift` already covers `App/Sources/**`. Verify the glob includes the new path.

Do **not** create standalone `.playground` files or bundles — they are deprecated in
Xcode 27.

## Step 5 — `local` dependency

Local dependencies are paths relative to the project root, pointing to a sibling directory
that contains its own `Package.swift`.

**Package track:**

```bash
swift package add-dependency ../MyOtherPackage
```

This adds a `.package(path: "../MyOtherPackage")` entry. Then wire the dependency to a
target with:

```bash
swift package add-target-dependency MyOtherPackage <TargetName>
```

**App / Tuist track:**

Add the package to `Project.swift`'s **top-level `packages:` array** as `.local(path:)`, then
reference its product from the target's `dependencies:` with `.package(product:)`:

```swift
let project = Project(
    name: "MyApp",
    packages: [
        .local(path: "../MyOtherPackage"),   // path relative to Project.swift
    ],
    targets: [
        .target(
            name: "MyApp", /* ... */
            dependencies: [.package(product: "MyOtherPackage")]
        ),
    ]
)
```

`.package(product:)` names the library product from the package's `Package.swift`
(`products: [.library(name: ...)]`), which need not equal the directory name. There is no
`targetDependency` API — do not invent one. Do **not** add local packages to
`Tuist/Package.swift` (external/remote deps only), and do **not** use `.project(target:path:)`
(that is for Tuist sub-projects, not SPM packages).

No `tuist install` is needed for local packages; prove with `tuist generate`.

### Cross-repo linking — choosing a topology

For a package that lives in a **separate repository**, pick per how you work with it:

| Topology | When | `Project.swift` | Target ref | `tuist install`? |
|---|---|---|---|---|
| **Local sibling path** | Active co-development; the other repo is checked out beside this one (`../<Repo>`) | `packages: [.local(path: "../<Repo>")]` | `.package(product: "<Name>")` | No |
| **Pinned version (remote)** | Consuming a released, tagged version; reproducible CI builds | `Tuist/Package.swift`: `.package(url: "https://…/<Repo>", from: "<x.y.z>")` | `.external(name: "<Name>")` | Yes |

**Recommended default: support both, with a documented switch.** Keep the pinned-version entry
in `Tuist/Package.swift` as the committed default (reproducible releases), and let a developer
temporarily swap to the local-path form in `Project.swift` for live co-development — e.g. gated
behind an env var read in the manifest, or an explained pair of commented blocks. Document which
form is active so `tuist generate` behaviour is never a surprise. Never commit a machine-specific
absolute path; local paths must be repo-relative (`../<Repo>`).

## Step 6 — `package` op (scaffold a colocated package, App/Tuist track only)

`/swift:project-add package --name <N> [--archetype library]` is the primary workflow for growing a
`swiftui-app-with-packages` project. It scaffolds a new colocated SPM package **and** wires it
into the app in one step. Reject it on Package-track projects (there is no `Project.swift` to
wire into — add a target instead).

1. **Gate.** Confirm `Project.swift` exists. Confirm `Packages/<N>/` does not already exist.
2. **Scaffold** `Packages/<N>/` using the `--archetype` layout (default `library`) from
   `../project-create/references/canonical-layouts.md`, including `Tests/<N>Tests/`:

   ```text
   Packages/<N>/
   ├── Package.swift          # platforms + one library product named <N>
   ├── Sources/<N>/
   └── Tests/<N>Tests/
   ```

   Minimal `Packages/<N>/Package.swift`:

   ```swift
   // swift-tools-version: 6.0
   import PackageDescription

   let package = Package(
       name: "<N>",
       platforms: [.macOS(.v14)],
       products: [.library(name: "<N>", targets: ["<N>"])],
       targets: [
           .target(name: "<N>"),
           .testTarget(name: "<N>Tests", dependencies: ["<N>"]),
       ]
   )
   ```

3. **Declare** the package in `Project.swift`'s top-level `packages:` array:
   `.local(path: "Packages/<N>")`.
4. **Wire** it into the chosen target's `dependencies:` with `.package(product: "<N>")`
   (default target: the app target).
5. **Prove** it: `tuist generate` must succeed and produce `<AppName>.xcworkspace`. (No
   `tuist install` — local packages resolve without it.) Then run `/swift:project-review` and confirm
   zero App-track wiring errors.

Do **not** add the package to `Tuist/Package.swift`, and do **not** use `.project(target:path:)`.

## Scope boundary

This skill is **additive only**. Explicitly out of scope:

- Renaming an existing target
- Removing an existing target
- Changing the archetype of an existing project
- Migrating from Package track to App track (or vice versa)

If a rename or removal is requested, stop and tell the user that those operations are not
supported by `project-add`. A future `project-rename` / `project-remove-target` skill is
planned.

## References

- `../project-create/references/canonical-layouts.md` — canonical folder trees (new
  projects only; `project-add` infers conventions for existing projects)
- `../project-create/references/xcode27-playground-placement.md` — `#Playground` macro
  rules and platform restrictions
- `../project-create/references/tuist-project-swift-dsl.md` — Tuist `Project.swift` DSL
  quick reference (App track)
- `../project-create/references/package-swift-target-types.md` — target factory methods

---

`assets/graph.mmd` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.
