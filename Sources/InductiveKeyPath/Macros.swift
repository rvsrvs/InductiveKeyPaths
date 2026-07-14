import TypeFamilies

/// Constructs an `InductiveKeyPath` from a composed key path literal,
/// preserving every intermediate type in the chain including `Next`.
///
///     let ikp = #inductive(\GrandParent.parent1.base1.i)
///     // type: InductiveKeyPath<GrandParent, Parent1, Int>
///
/// Use this overload (via an explicit type annotation) when you need to
/// constrain the intermediate type for type-restricted function parameters:
///
///     let ikp: InductiveKeyPath<_, Post, _> = #inductive(\Blog.featured.title)
///
/// The key path literal must have an explicit root type.
/// Subscripts and optional-chain components are not supported in v1.
@freestanding(expression)
public macro inductive<Root, Next, Value>(
    _ keyPath: KeyPath<Root, Value>
) -> InductiveKeyPath<Root, Next, Value> = #externalMacro(module: "InductiveKeyPathMacros", type: "InductiveMacro")

/// Constructs an `AnyInductiveKeyPath` from a composed key path literal, erasing `Next`.
///
/// Use this overload when `Next` is unimportant — typically for local bindings:
///
///     let ikpDiv  = #inductive(\Company.division)
///     let ikpDept = #inductive(\Company.division.region.hub.department)
///
/// The returned `AnyInductiveKeyPath<Root, Value>` conforms to `InductiveKeyPathElement` and
/// works with all cross-type algebra operators (`>=~`, `<=~`, `~=`, `classify`, …).
/// When you need the `Next` type preserved, annotate the binding explicitly:
///
///     let ikp: InductiveKeyPath<_, Post, _> = #inductive(\Blog.featured.title)
///
/// The key path literal must have an explicit root type.
/// Subscripts and optional-chain components are not supported in v1.
@freestanding(expression)
public macro inductive<Root, Value>(
    _ keyPath: KeyPath<Root, Value>
) -> AnyInductiveKeyPath<Root, Value> = #externalMacro(
    module: "InductiveKeyPathMacros",
    type: "AnyInductiveKeyPathMacro"
)

// MARK: - #inductiveDecl

/// Access modifier applied to an `#inductiveDecl`-generated `let` declaration.
public enum KeyPathAccess {
    case `internal`
    case `public`
    case `private`
    case `fileprivate`
    case package
}

/// Declares a named `let` or `static let` binding for an `InductiveKeyPath` constructed from a
/// key path literal, with the intermediate and value types fully inferred.
///
///     #inductiveDecl("hubCity", \Company.division.region.hub.city)
///     // expands to: let hubCity = InductiveKeyPath(\Company.division, ...)
///
///     #inductiveDecl("hubCity", \Company.division.region.hub.city, access: .public, static: true)
///     // expands to: public static let hubCity = InductiveKeyPath(\Company.division, ...)
///
/// The key path literal must have an explicit root type.
/// Subscripts and optional-chain components are not supported in v1.
///
/// Note: `#inductiveDecl` only works inside type bodies (`struct`, `class`, `enum`, `extension`).
/// For local bindings in function bodies, use `#inductive` instead.
@freestanding(declaration, names: arbitrary)
public macro inductiveDecl<Root, Value>(
    _ name: String,
    _ keyPath: KeyPath<Root, Value>,
    access: KeyPathAccess = .internal,
    static: Bool = false
) = #externalMacro(module: "InductiveKeyPathMacros", type: "InductiveDeclMacro")

// MARK: - @Prism

/// Generates all three optic layers from an enum annotation:
/// - Layer 1: `CasePathable` + `AllCasePaths` conformance
/// - Layer 2 + 3: `Prisms` namespace with `InductiveCasePath` statics and `PrismTypes` node structs
///
///     @Prism
///     public enum OrgUnit { case division(Division); case contractor(String); case inactive }
///
/// The macro is applied to an enum and produces:
/// - `extension OrgUnit: CasePathable { public struct AllCasePaths { ... } }`
/// - `public enum Prisms { ... }` as a member of `OrgUnit`
@attached(
    member,
    names: named(Prisms)
)
@attached(
    extension,
    conformances: CasePathable,
    names: named(AllCasePaths), named(allCasePaths)
)
public macro Prism() = #externalMacro(
    module: "InductiveKeyPathMacros",
    type: "PrismAttachedMacro"
)
