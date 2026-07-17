import TypeFamilies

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
    module: "OpticsMacros",
    type: "PrismAttachedMacro"
)

// MARK: - #inductive (CasePath overloads)

/// Constructs an `InductiveCasePath` from a case path literal,
/// preserving `Next` (the first-hop intermediate type) in the chain.
///
///     let p: InductiveCasePath<Root1, Branch1, Leaf1> = #inductive(\Root1.Cases.branch.left)
///
/// The key path literal must have an explicit root type and every intermediate
/// enum must be `CasePathable` (annotated with `@Prism` or a manual conformance).
@freestanding(expression)
public macro inductive<Root, Next, Value>(
    _ casePath: CasePath<Root, Value>
) -> InductiveCasePath<Root, Next, Value> = #externalMacro(
    module: "OpticsMacros", type: "InductiveCasePathMacro"
)

/// Constructs an `AnyInductiveCasePath` from a case path literal, erasing `Next`.
///
/// Use this overload when the intermediate type is irrelevant:
///
///     let p = #inductive(\Root1.Cases.branch)   // AnyInductiveCasePath<Root1, Branch1>
///
/// When `Next` matters, use an explicit type annotation:
///
///     let p: InductiveCasePath<Root1, Branch1, _> = #inductive(\Root1.Cases.branch.left)
///
/// The key path literal must have an explicit root type.
@freestanding(expression)
public macro inductive<Root, Value>(
    _ casePath: CasePath<Root, Value>
) -> AnyInductiveCasePath<Root, Value> = #externalMacro(
    module: "OpticsMacros", type: "AnyInductiveCasePathMacro"
)
