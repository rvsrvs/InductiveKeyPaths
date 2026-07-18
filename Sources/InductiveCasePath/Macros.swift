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

// MARK: - #inductive (CasePath overload)

/// Constructs an inductive case path from a case path literal.
///
/// The returned `AnyInductiveCasePath<Root, Value>` conforms to `InductiveCasePathElement`
/// and works with all cross-type algebra operators.
///
///     let p = #inductive(\Root1.Cases.branch)   // AnyInductiveCasePath<Root1, Branch1>
///
/// The key path literal must have an explicit root type and every intermediate
/// enum must be `CasePathable` (annotated with `@Prism` or a manual conformance).
@freestanding(expression)
public macro inductive<Root, Value>(
    _ casePath: CasePath<Root, Value>
) -> AnyInductiveCasePath<Root, Value> = #externalMacro(
    module: "OpticsMacros", type: "AnyInductiveCasePathMacro"
)
