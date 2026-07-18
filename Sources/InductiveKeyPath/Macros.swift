import TypeFamilies

/// Constructs an `AnyInductiveKeyPath` from a composed key path literal, erasing the concrete
/// GADT type into the type-erased wrapper. For a result typed as `some InductiveKeyPathElement`,
/// use the wrapped form directly:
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
