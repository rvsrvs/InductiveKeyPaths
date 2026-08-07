// MARK: - @Lens (attached)

/// Promotes a key path to a `DependentTypes`-conforming type where `D` is the
/// concrete GADT type — `InductiveWritableKeyPath.Leaf` for single-hop paths, or
/// `InductiveWritableKeyPath.Branch<Root, Next, Tail>` for multi-hop paths.
///
/// The annotated struct must be empty. The macro generates a single extension
/// conforming to `DependentTypes` with `static let value` holding the promoted
/// `Leaf` or `Branch` value.
///
/// In addition to the `DependentTypes` conformance, `@Lens` generates a zero-byte
/// `public enum XxxHop {}` token type on the root type for each property hop in the
/// key path. The token name is the property name in UpperCamelCase followed by `Hop`
/// (e.g. `department` → `DepartmentHop`). These token types serve as the
/// `PathHopID = ObjectIdentifier(XxxHop.self)` hop identifiers stored in each
/// `Leaf`/`Branch` node, enabling cross-family `isSuperpath`/`isSubpath` comparison
/// without any `String` allocation.
///
/// `@Lens` is **writable-by-default**: the promoted `value` is an `InductiveWritableKeyPath` lens
/// (`get`/`set`/`modify`). Pass `readOnly: true` to promote a read-only `InductiveKeyPath` getter
/// instead. Under the writable default a `let` hop fails to coerce to `WritableKeyPath`, and the
/// compiler rejects it at the generated `static let value` — move that site to `readOnly: true`.
///
/// Two equivalent syntactic forms are accepted:
///
///     // Rooted form — root type in the key path:
///     @Lens(keyPath: \Company.division.region.hub)                 // lens (writable)
///     public struct CompanyDivisionRegionHub {}
///
///     // Read-only opt-out:
///     @Lens(keyPath: \Company.division.region.hub, readOnly: true) // getter (read-only)
///     public struct CompanyDivisionRegionHubReadOnly {}
///
///     // Generic form — root type as a type argument, relative key path:
///     @Lens<Company>(keyPath: \.division.region.hub)
///     public struct CompanyDivisionRegionHub {}
///
/// `readOnly:` must be a boolean literal. Can only be applied to a struct.
@attached(extension, conformances: DependentTypes, names: named(value), arbitrary)
public macro Lens<Root, Value>(
    keyPath: KeyPath<Root, Value>,
    readOnly: Bool = false
) = #externalMacro(module: "OpticsMacros", type: "LensAttachedMacro")

/// Generic form: supply `Root` as a type argument and use a relative key path.
/// Equivalent to the rooted form above; the compiler binds the type argument
/// to `Root` so the relative key path `\.foo` is typed as `PartialKeyPath<Root>`.
/// Writable-by-default with a `readOnly:` opt-out, exactly as the rooted form.
///
///     @Lens<Company>(keyPath: \.division.region.hub)
///     public struct CompanyDivisionRegionHub {}
///
/// Can only be applied to a struct.
@attached(extension, conformances: DependentTypes, names: named(value), arbitrary)
public macro Lens<Root>(
    keyPath: PartialKeyPath<Root>,
    readOnly: Bool = false
) = #externalMacro(module: "OpticsMacros", type: "LensAttachedMacro")
