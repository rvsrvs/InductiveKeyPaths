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
