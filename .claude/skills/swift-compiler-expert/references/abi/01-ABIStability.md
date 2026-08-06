# ABI Stability, `@frozen`, `@inlinable`, and Resilience

Swift's ABI stability model lets a compiled client binary load a newer version of a
library without recompilation — as long as the library's ABI-stable declarations have
not changed in a breaking way. Understanding these rules is mandatory when shipping a
library with `BUILD_LIBRARY_FOR_DISTRIBUTION` enabled.

---

## Library evolution mode

ABI stability is opt-in per library. Enable it in `Package.swift`:

```swift
.target(
    name: "MyLibrary",
    swiftSettings: [
        .unsafeFlags(["-enable-library-evolution"])
        // Or, for SPM with Swift 5.9+:
        // .enableUpcomingFeature("LibraryEvolution")  // check toolchain flag name
    ]
)
```

Or via Xcode build setting: `BUILD_LIBRARY_FOR_DISTRIBUTION = YES`.

When library evolution is enabled, the compiler generates a `.swiftinterface` file
alongside the `.swiftmodule`. Clients read the `.swiftinterface` for type layout and
function signatures, and the `.swiftmodule` for internal optimisation hints.

---

## Resilience: what the compiler guarantees without `@frozen`

For a non-`@frozen` struct or enum in a library-evolution-enabled module:

- **Struct:** clients must treat the type as having an *opaque* layout. They cannot
  assume field offsets, size, or alignment. All field access goes through resilience
  thunks. Adding or reordering stored properties is not an ABI break.
- **Enum:** clients cannot exhaustively switch without a `@unknown default` case.
  The compiler enforces this via a warning (and, with `SWIFT_WARN_ABOUT_INCOMPLETE_OPTIMIZATION_REMARKS`, an error). Adding a new case is not an ABI break.

---

## `@frozen`

`@frozen` commits a struct or enum's layout to clients, allowing them to be stored
inline without indirection. This is an **irrevocable ABI commitment**:

```swift
@frozen
public struct InductiveKeyPathStep<Root, Value> {
    public let offset: Int
    public let keyPath: KeyPath<Root, Value>
}
```

Obligations of `@frozen`:

- **Struct:** no stored properties may be added, removed, or reordered after the type
  is shipped. Changing a stored property's type is also an ABI break. Computed
  properties and methods may be added freely.
- **Enum:** no new cases may be added. The `@unknown default` exhaustiveness pattern
  is not needed; clients can switch exhaustively without it.
- **All stored properties must be public or `@usableFromInline`**, because clients
  embed the full layout inline — they must see every field.

### When to add `@frozen`

Add it when:

- The type is a fundamental value type in a stable public API (e.g., a key-path step,
  a geometry primitive) whose layout is unlikely to change.
- Performance is critical and the indirection of a resilient load is measurable.
- You are certain that no new stored properties will be needed.

Do **not** add it to:

- Types that are still evolving — the commitment is permanent once clients compile against it.
- Types with private stored properties that may need to change.
- Enums where new cases are plausible (network status, error kinds, option sets backed by flags).

### `@frozen` in InductiveKeyPath

The InductiveKeyPath library uses `@frozen` on core key-path step and wrapper types
where performance of repeated traversal is critical and the layout is stable by design.
Before adding `@frozen` to any new type, confirm:

1. The type's stored properties are finalised.
2. All stored properties are `public` or `@usableFromInline`.
3. The decision is documented in the type's declaration comment.

---

## `@inlinable` and ABI

`@inlinable` publishes a function body across the ABI boundary. Its interaction with
library evolution:

- The function body is embedded in the `.swiftinterface` — it becomes part of the ABI.
- The function *also* has an ABI entry point (symbol) in the library binary, for
  clients that do not specialise it or for compatibility with older compilers.
- Changing the `@inlinable` body is an ABI break for clients that compiled against
  the old body.

See [../generics/03-ProtocolWitnessTables.md](../generics/03-ProtocolWitnessTables.md)
for the full `@inlinable` / `@_alwaysEmitIntoClient` comparison.

---

## ABI-breaking vs ABI-compatible changes

### ABI-breaking changes (require a major version bump)

| Change | Applies to |
|---|---|
| Adding a stored property | `@frozen` struct |
| Removing or reordering stored properties | `@frozen` struct |
| Adding a new enum case | `@frozen` enum |
| Removing a `public` declaration | Any exported declaration |
| Changing a function's parameter or return type | Any exported function |
| Changing a `@frozen` stored property's type | `@frozen` struct |
| Removing `@frozen` from a previously frozen type | Any `@frozen` type |

### ABI-compatible changes (safe to ship without recompilation)

| Change | Applies to |
|---|---|
| Adding a stored property | Non-`@frozen` struct |
| Adding a new enum case | Non-`@frozen` enum |
| Adding a computed property or method | Any type |
| Adding a new `public` overload | Any module |
| Adding a `@_alwaysEmitIntoClient` helper | Any module |
| Changing a function body without changing its signature | Non-`@inlinable` function |

---

## Checking `.swiftinterface`

After building with library evolution enabled, inspect the generated interface:

```bash
# Show the swiftinterface for a built framework:
cat .build/release/MyLibrary.framework/Modules/MyLibrary.swiftmodule/*.swiftinterface
```

The `.swiftinterface` must compile cleanly with any supported Swift toolchain version
in your support window. Automated CI should verify this with at least the minimum and
maximum supported Swift versions.
