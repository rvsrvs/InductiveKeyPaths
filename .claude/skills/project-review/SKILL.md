---
name: project-review
description: This skill should be used when the user asks to audit a Swift project's folder structure or manifest hygiene, check whether a project matches the canonical layout, or run a project health check before distributing or reviewing a package.
---

# project-review

Audit a Swift project's folder structure and `Package.swift` / `Project.swift` manifest
hygiene against the canonical layout. Produces warnings by default; `--strict` promotes
folder-structure deviations to errors.

## Invocation

```text
/project-review
/project-review --strict
```

Arguments:

- `--strict` — promotes folder-structure deviations from warnings to errors (manifest
  hygiene issues are always errors regardless of flag)

## Step 1 — Detect track

Identify the project track from the files at the project root:

| Detection file | Track | Toolchain |
|---|---|---|
| `Package.swift` only | Package | `swift package` subcommands |
| `Project.swift` only | App / Tuist | Tuist + `swift package` for deps |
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

If no manifest is found, stop and report. Do not create one.

## Step 2 — Infer existing conventions

Do **not** assume the canonical layout on existing projects. Inspect the actual folder
structure before running checks:

- **Sources root:** look for `Sources/`, `App/Sources/`, or a flat layout.
- **Tests root:** look for `Tests/`, `AppTests/`, or colocated `*Tests` directories.
- **Playground location:** check for `Sources/Playgrounds/` (Package) or
  `App/Sources/Playgrounds/` (App).
- **Target names:** read manifest to learn the naming convention in use.
- **`Packages/` directory:** note all subdirectories; each must have its own `Package.swift`.

The inferred conventions are the baseline for checks — a deviation is measured against
what the project declared, not only against the canonical layout.

## Step 3 — Run Package-track checks

Run these seven checks when the track is Package (or for `Packages/` members in Hybrid):

### P1 — Missing platforms declaration

Check that `Package.swift` includes a top-level `platforms:` argument.

- **Missing:** error (not warning) — affects all consumers of the package.

### P2 — Implementation target leaked as product

Check that no macro implementation target (`<Name>Impl`, `<Name>MacroImpl`) or dev-only
target (`Playgrounds`, `<Name>Client`) appears as an entry under `products:`.

- **Violation:** error — exposes internal symbols to package consumers.

### P3 — swift-tools-version too low

Check the `// swift-tools-version:` line against feature requirements:

| Feature in use | Minimum tools version |
|---|---|
| `.macro(...)` target type | 5.9 |
| Package traits | 6.0 |
| `PackageDescription` 6 language mode | 6.0 |

- **Below floor:** error — the package will not build on toolchains that enforce the version.

### P4 — unsafeFlags on non-embedded target

Check that `swiftSettings: [.unsafeFlags([...])]` appears only on embedded targets (those
with the Embedded experimental feature flag). Any other target with `unsafeFlags` makes
the package **ineligible as a dependency** for downstream packages.

- **Violation:** error — silently breaks downstream consumers.

### P5 — Missing test target

Check that every non-dev source target has a corresponding test target:

- `<Name>` source target → `<Name>Tests` test target expected.
- Dev-only targets (`<Name>Client`, `Playgrounds`) are exempt.
- Embedded targets: host-only test target accepted.

- **Missing:** warning (default) / error (`--strict`).

### P6 — Standalone playground file present

Check that no `*.playground` bundle or directory exists anywhere in the project. Xcode 27
deprecated standalone playground files in favour of `#Playground { }` blocks.

- **Present:** warning (default) / error (`--strict`).

### P7 — Folder structure deviations

Compare the actual `Sources/` layout against the inferred expected structure (from manifest
targets). Flag:

- Targets declared in `Package.swift` with no corresponding `Sources/<TargetName>/` directory.
- Directories under `Sources/` with no corresponding target in `Package.swift`.
- `Tests/` directories with no corresponding test target.

Cross-reference the canonical layouts in
`../project-create/references/canonical-layouts.md` when the project was scaffolded from
a known archetype (detectable by naming convention).

- **Deviation:** warning (default) / error (`--strict`).

## Step 4 — Run App-track checks

Run these four checks when the track is App / Tuist (or the `App/` layer in Hybrid):

### A1 — Packages/ members not all referenced in Project.swift

Check that every immediate subdirectory under `Packages/` that contains a `Package.swift`
is referenced as a local dependency in `Project.swift`.

- **Missing reference:** error — the colocated package is present but silently unused.

### A2 — Colocated package declared as external

Check that `Tuist/Package.swift` does not list a `.package(path:)` entry pointing to a
`Packages/` subdirectory. Colocated packages must be referenced from `Project.swift` as
local dependencies, not declared as external packages.

- **Violation:** error — creates a duplicate resolution path and can cause build conflicts.

### A3 — Test scheme absent

Check that `Project.swift` declares at least one scheme that includes the app's test target
(the target named `<Name>Tests` or `AppTests`).

- **Missing:** warning (default) / error (`--strict`).

### A4 — Generated files committed

Check the working tree (and `.gitignore`) for committed generated artifacts:

- `*.xcodeproj` directories
- `*.xcworkspace` directories
- `.tuist-build/` directory
- `.build/` directory (if not in `.gitignore`)

Run `git ls-files | grep -E '\.xcodeproj|\.xcworkspace'` to detect committed generated
files.

- **Committed generated file:** error — generated artifacts must never be committed; the
  `.xcworkspace` is the ephemeral product of `tuist generate`.

## Step 5 — Format and report findings

Collect all findings into a structured report:

```text
## project-review — <project name> (<track>)

### Errors (N)
- [P1] Missing platforms declaration in Package.swift
- [A4] Committed generated file: MyApp.xcworkspace

### Warnings (N)
- [P5] No test target found for target 'MyFeature'
- [P7] Sources/Scratch/ has no corresponding target in Package.swift

### Passed (N checks)
- [P2] No implementation targets leaked as products
- ...
```

If `--strict` was passed, report the flag and state that folder-structure deviations (P5,
P6, P7, A3) have been promoted to errors.

## Step 6 — Optional delegation

At explicit user request only (not by default):

- **`package-standards-review`** — deeper code quality audit beyond manifest hygiene.
  Invoke as `/package-standards-review --low` for a quick sweep or `--full` for a
  comprehensive review.
- **`swift-project-rules` AST lint** — static analysis of Swift source files.
  Run under `--strict` when requested:

```bash
swift run --package-path "$(git rev-parse --show-toplevel)/.claude/skills/swift-project-rules/SwiftProjectRules" \
  SwiftProjectRules <path/to/source/file.swift>
```

Do **not** invoke these automatically. Suggest them in the findings report when
manifest or folder-structure issues indicate potential code quality concerns.

## Scope boundary

This skill is **read-only**. It audits and reports; it does not modify any files.

Explicitly out of scope:

- Fixing manifest or folder issues (use `project-add` for additive changes)
- Renaming or removing targets
- Migrating from Package track to App track
- Full code quality review (delegate to `package-standards-review`)

## References

- `../project-create/references/canonical-layouts.md` — folder trees for all six
  archetypes (cross-reference for P7)
- `../project-create/references/package-swift-target-types.md` — target factory methods
  and product visibility rules

---

`assets/graph.mmd` · `assets/graph.md` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.
