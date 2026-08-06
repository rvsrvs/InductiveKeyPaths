# Xcode 27 Playground Placement

Xcode 27 replaced standalone `.playground` bundles with inline `#Playground { }` blocks.
**Standalone `.playground` files are deprecated and must not be generated or referenced.**

---

## The `#Playground` macro

The `#Playground` macro requires `import Playgrounds`. It creates an interactive playground
page within a regular Swift source file. Xcode detects `#Playground { }` blocks and renders
them as playground pages in the canvas.

Minimal stub:

```swift
import Playgrounds

#Playground("Examples") {
    // Interactive code here
}
```

Multiple `#Playground` blocks may appear in a single file.

---

## Platform restrictions

| Platform | `import Playgrounds` supported | Notes |
|---|---|---|
| macOS 14+ | Yes | Full canvas support |
| iOS 17+ (simulator) | Yes | Canvas available in Xcode simulator |
| watchOS / tvOS | No | Canvas not supported |
| visionOS | Yes (simulator) | Canvas available |
| Embedded Swift | **No** | `import Playgrounds` unavailable for embedded targets; omit entirely |

---

## Placement table

| Context | Location | Target type | Committed? |
|---|---|---|---|
| Package (macro / library) | `Sources/Playgrounds/` | `.target(name: "Playgrounds")` — no product | Yes |
| App target (swiftui-app) | `App/Sources/Playgrounds/` | Source group inside app target | Yes |
| Colocated package (swiftui-app-with-packages) | `Packages/<Name>/Sources/Playgrounds/` | `.target(name: "Playgrounds")` — no product | Yes |
| Embedded Swift | Not supported | — | — |

---

## Package.swift declaration for a Playgrounds target

```swift
.target(
    name: "Playgrounds",
    dependencies: ["MyMacro"],   // or ["MyLibrary"]
    path: "Sources/Playgrounds"
)
// No corresponding .library() or .executable() product entry
```

The `Playgrounds` target is intentionally excluded from `products`. It is a dev-only helper.

---

## App-track placement notes

In an App track project, playground files live in a **source group** inside the app target —
not in a separate SPM target. The `App/Sources/Playgrounds/` directory is listed under the
app target's `sources` glob in `Project.swift`:

```swift
sources: ["App/Sources/**"]   // automatically picks up Playgrounds/
```

No separate target declaration is needed for the app track.

---

## Migration from standalone `.playground` files

To migrate an existing `.playground` bundle:

1. Create the `Sources/Playgrounds/` directory and add it as a no-product target.
2. Copy playground pages as `.swift` files.
3. Replace each page's content with `import Playgrounds` at the top and wrap interactive
   code in `#Playground("PageName") { ... }`.
4. Delete the `.playground` bundle and remove any `.gitignore` entries for it.

---

## Anti-patterns to avoid

- Do not create `.playground` files or directories — deprecated in Xcode 27.
- Do not add `Playgrounds` to `products` in `Package.swift` — it is dev-only.
- Do not use `import Playgrounds` in non-Playground targets — it adds an unnecessary dependency.
- Do not place playground files in embedded Swift targets — `import Playgrounds` is unavailable.
