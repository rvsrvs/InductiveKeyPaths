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
