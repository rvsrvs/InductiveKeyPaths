/// Constructs an `InductiveKeyPath` from a composed key path literal,
/// preserving every intermediate type in the chain.
///
///     let ikp = #inductive(\GrandParent.parent1.base1.i)
///     // type: InductiveKeyPath<GrandParent, Parent1, Int>
///
/// The key path literal must have an explicit root type.
/// Subscripts and optional-chain components are not supported in v1.
@freestanding(expression)
public macro inductive<Root, Next, Value>(
    _ keyPath: KeyPath<Root, Value>
) -> InductiveKeyPath<Root, Next, Value> = #externalMacro(module: "InductiveKeyPathMacros", type: "InductiveMacro")

// MARK: - #keypath

/// Access modifier applied to a `#keypath`-generated `let` declaration.
public enum KeyPathAccess {
    case `internal`
    case `public`
    case `private`
    case `fileprivate`
    case `package`
}

/// Declares a named `let` binding for an `InductiveKeyPath` constructed from a
/// key path literal, with the intermediate and value types fully inferred.
///
///     #keypath("hubCity", \Company.division.region.hub.city)
///     // expands to: let hubCity = InductiveKeyPath(\Company.division, ...)
///
/// The key path literal must have an explicit root type.
/// Subscripts and optional-chain components are not supported in v1.
@freestanding(declaration, names: arbitrary)
public macro keypath<Root, Value>(
    _ name: String,
    _ keyPath: KeyPath<Root, Value>
) = #externalMacro(module: "InductiveKeyPathMacros", type: "KeypathMacro")

/// Declares a named `let` binding with an explicit access modifier.
///
///     #keypath("hubCity", \Company.division.region.hub.city, access: .public)
///     // expands to: public let hubCity = InductiveKeyPath(\Company.division, ...)
@freestanding(declaration, names: arbitrary)
public macro keypath<Root, Value>(
    _ name: String,
    _ keyPath: KeyPath<Root, Value>,
    access: KeyPathAccess
) = #externalMacro(module: "InductiveKeyPathMacros", type: "KeypathMacro")

/// Declares a named `static let` binding for an `InductiveKeyPath`.
///
///     #keypath("hubCity", \Company.division.region.hub.city, static: true)
///     // expands to: static let hubCity = InductiveKeyPath(\Company.division, ...)
@freestanding(declaration, names: arbitrary)
public macro keypath<Root, Value>(
    _ name: String,
    _ keyPath: KeyPath<Root, Value>,
    `static`: Bool
) = #externalMacro(module: "InductiveKeyPathMacros", type: "KeypathMacro")

/// Declares a named `static let` binding with an explicit access modifier.
///
///     #keypath("hubCity", \Company.division.region.hub.city, access: .public, static: true)
///     // expands to: public static let hubCity = InductiveKeyPath(\Company.division, ...)
@freestanding(declaration, names: arbitrary)
public macro keypath<Root, Value>(
    _ name: String,
    _ keyPath: KeyPath<Root, Value>,
    access: KeyPathAccess,
    `static`: Bool
) = #externalMacro(module: "InductiveKeyPathMacros", type: "KeypathMacro")

// MARK: - @Inductive (attached)

/// Generates a `DependentTypes` conformance extension for the attached struct,
/// providing `value` (the full `InductiveKeyPath`) and `next` (the first intermediate type).
///
///     @Inductive(keyPath: \Company.division.region.hub.city)
///     public struct HubCity: DependentTypes { }
///
/// Expands to:
///
///     extension HubCity: DependentTypes {
///         #keypath("value", \Company.division.region.hub.city, access: .public, static: true)
///         var next: D.Next.Type { D.Next.self }
///     }
///
/// The key path literal must have an explicit root type.
/// Can only be applied to a struct.
@attached(extension, conformances: DependentTypes, names: named(value), named(next))
public macro Inductive<Root, Value>(
    keyPath: KeyPath<Root, Value>
) = #externalMacro(module: "InductiveKeyPathMacros", type: "InductiveAttachedMacro")

/// Generates a `DependentTypes` conformance for the outer struct **and** a fully-typed
/// nested struct hierarchy — one named struct per intermediate hop — each itself conforming
/// to `DependentTypes` with its own prefix `value` key path.
///
/// The root type can be supplied either inline in the key path literal or as an explicit
/// generic argument:
///
///     // Rooted form — root type in the key path:
///     @Inductive(rootKeyPath: \Company.division.region.hub)
///     public struct CompanyToHub {}
///
///     // Generic form — root type as a type argument, relative key path:
///     @Inductive<Company>(rootKeyPath: \.division.region.hub)
///     public struct CompanyToHub {}
///
/// Both expand identically: an extension conforming `CompanyToHub` to `DependentTypes`
/// (with the full key path as `value`), plus members: `typealias Root = Company` and a
/// nested struct per intermediate hop (`Division`, `Region`, `Hub`), each also conforming
/// to `DependentTypes` with the prefix path ending at that hop.
///
/// Intermediate struct names are derived by converting each key path component to
/// UpperCamelCase (`division` → `Division`, `hubCity` → `HubCity`).
///
/// Can only be applied to a struct.
@attached(member, names: named(Root), arbitrary)
@attached(extension, conformances: DependentTypes, names: named(value), named(next), named(keyPath))
public macro Inductive<Root, Value>(
    rootKeyPath: KeyPath<Root, Value>
) = #externalMacro(module: "InductiveKeyPathMacros", type: "InductiveAttachedMacro")

/// Generic form: supply `Root` as a type argument and use a relative key path.
/// Equivalent to the rooted form above; the compiler binds the type argument
/// to `Root` so the relative key path `\.foo` is typed as `PartialKeyPath<Root>`.
///
///     @Inductive<Company>(rootKeyPath: \.division.region.hub)
///     public struct CompanyToHub {}
///
/// Can only be applied to a struct.
@attached(member, names: named(Root), arbitrary)
@attached(extension, conformances: DependentTypes, names: named(value), named(next), named(keyPath))
public macro Inductive<Root>(
    rootKeyPath: PartialKeyPath<Root>
) = #externalMacro(module: "InductiveKeyPathMacros", type: "InductiveAttachedMacro")

/// Same as `Inductive(rootKeyPath:)` but with explicit names for every struct in the
/// generated hierarchy, including the leaf.  `names` must contain exactly as many entries
/// as there are key path components (one per hop).
///
///     @Inductive(rootKeyPath: \Company.division.region.hub, names: ["Div", "Reg", "Hub"])
///     public struct CompanyToHub {}
///
/// Can only be applied to a struct.
@attached(member, names: named(Root), arbitrary)
@attached(extension, conformances: DependentTypes, names: named(value), named(next), named(keyPath))
public macro Inductive<Root, Value>(
    rootKeyPath: KeyPath<Root, Value>,
    names: [String]
) = #externalMacro(module: "InductiveKeyPathMacros", type: "InductiveAttachedMacro")

/// Generic form of `Inductive(rootKeyPath:names:)`: supply `Root` as a type argument
/// and use a relative key path with explicit struct names.
///
///     @Inductive<Company>(rootKeyPath: \.division.region.hub, names: ["Div", "Reg", "Hub"])
///     public struct CompanyToHub {}
///
/// Can only be applied to a struct.
@attached(member, names: named(Root), arbitrary)
@attached(extension, conformances: DependentTypes, names: named(value), named(next), named(keyPath))
public macro Inductive<Root>(
    rootKeyPath: PartialKeyPath<Root>,
    names: [String]
) = #externalMacro(module: "InductiveKeyPathMacros", type: "InductiveAttachedMacro")
