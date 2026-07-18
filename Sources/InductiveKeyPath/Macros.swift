import TypeFamilies

/// Constructs an `AnyInductiveKeyPath` from a composed key path literal, erasing the intermediate type.
///
/// Use this for local bindings when the intermediate type is unimportant:
///
///     let ikpDiv  = #inductive(\Company.division)
///     let ikpDept = #inductive(\Company.division.region.hub.department)
///
/// The returned `AnyInductiveKeyPath<Root, Value>` conforms to `InductiveKeyPathElement` and
/// works with all cross-type algebra operators (`>=~`, `<=~`, `~=`, `classify`, …).
///
/// The key path literal must have an explicit root type.
/// Subscripts and optional-chain components are not supported in v1.
@freestanding(expression)
public macro inductive<Root, Value>(
    _ keyPath: KeyPath<Root, Value>
) -> AnyInductiveKeyPath<Root, Value> = #externalMacro(
    module: "OpticsMacros",
    type: "AnyInductiveKeyPathMacro"
)
