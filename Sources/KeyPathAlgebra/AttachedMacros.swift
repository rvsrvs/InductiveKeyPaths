// MARK: - @Lens (attached)

/// Promotes a key path to a `DependentTypes`-conforming type where `D` is the
/// concrete GADT type — `InductiveKeyPath.Leaf` for single-hop paths, or
/// `InductiveKeyPath.Branch<Root, Next, Tail>` for multi-hop paths.
///
/// The annotated struct must be empty. The macro generates a single extension
/// conforming to `DependentTypes` with `static let value` holding the promoted
/// `InductiveKeyPath.Leaf` or `InductiveKeyPath.Branch` value.
///
/// Two equivalent syntactic forms are accepted:
///
///     // Rooted form — root type in the key path:
///     @Lens(keyPath: \Company.division.region.hub)
///     public struct CompanyDivisionRegionHub {}
///
///     // Generic form — root type as a type argument, relative key path:
///     @Lens<Company>(keyPath: \.division.region.hub)
///     public struct CompanyDivisionRegionHub {}
///
/// Can only be applied to a struct.
@attached(extension, conformances: DependentTypes, names: named(value))
public macro Lens<Root, Value>(
    keyPath: KeyPath<Root, Value>
) = #externalMacro(module: "OpticsMacros", type: "LensAttachedMacro")

/// Generic form: supply `Root` as a type argument and use a relative key path.
/// Equivalent to the rooted form above; the compiler binds the type argument
/// to `Root` so the relative key path `\.foo` is typed as `PartialKeyPath<Root>`.
///
///     @Lens<Company>(keyPath: \.division.region.hub)
///     public struct CompanyDivisionRegionHub {}
///
/// Can only be applied to a struct.
@attached(extension, conformances: DependentTypes, names: named(value))
public macro Lens<Root>(
    keyPath: PartialKeyPath<Root>
) = #externalMacro(module: "OpticsMacros", type: "LensAttachedMacro")
