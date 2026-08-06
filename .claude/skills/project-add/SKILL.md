---
name: project-add
description: This skill should be used when the user asks to add a target, dependency, or playground to an existing Swift project — whether it is a Package-track (Package.swift) or App-track (Project.swift) project.
---

# project-add

Add a target, dependency, or playground to an existing Swift project. Infers local
conventions from the actual project layout — does not enforce the canonical layout on
pre-existing projects. Additive only: renaming and removing targets are out of scope.

## Invocation

```text
/project-add target --type library --name MyNewLib
/project-add target --type executable --name MyTool
/project-add target --type test --name MyLibTests
/project-add target --type macro --name MyNewMacro
/project-add target --type playground --name Examples
/project-add dependency --url https://github.com/owner/repo --from 1.0.0
/project-add dependency --local ../MyOtherPackage
/project-add playground --name Examples
```

Arguments:

- `target --type <type>` — one of: `library`, `executable`, `test`, `macro`, `playground`
- `target --name <Name>` — PascalCase name for the new target
- `dependency --url <url> --from <version>` — remote SPM dependency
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

No `swift package` subcommands exist for the Tuist manifest:

- **New app target or source group:** edit `Project.swift` directly, following the DSL
  already in use. See `../project-create/references/tuist-project-swift-dsl.md`.
- **External SPM dependency:** edit `Tuist/Package.swift`, following the pattern already
  present in `Tuist/Package.swift`.
- **Local package dependency:** add the relative path reference in `Project.swift` under
  the target's `dependencies:` array; ensure the package is under `Packages/` (not in
  `Tuist/Package.swift`, which is for external repos only).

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

Edit `Project.swift` to reference the local package under the target's `dependencies:`
array using the Tuist `targetDependency` syntax. The local package must live under
`Packages/` for colocated packages, or as a sibling path reference for external local
packages. Do **not** add local packages to `Tuist/Package.swift` — `Tuist/Package.swift` is for
external (remote) dependencies only.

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

`assets/graph.mmd` · `assets/graph.md` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.
