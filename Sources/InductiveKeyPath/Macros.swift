import TypeFamilies

/// Constructs an inductive key path from a composed key path literal.
///
/// Returns the concrete GADT struct: `InductiveKeyPath.Leaf<Root, Value>` for
/// single-hop paths, `InductiveKeyPath.Branch<Root, Next, Tail>` for multi-hop paths.
/// The returned value conforms to `InductiveKeyPathElement` and works with all
/// cross-type algebra operators (`>=~`, `<=~`, `~=`, `classify`, …).
///
///     let ikpDiv  = #inductive(\Company.division)
///     let ikpDept = #inductive(\Company.division.region.hub.department)
///
/// The key path literal must have an explicit root type.
/// Subscripts and optional-chain components are not supported in v1.
@freestanding(expression)
public macro inductive<Root, Value>(
    _ keyPath: KeyPath<Root, Value>
) -> any InductiveKeyPathElement<Root, Value> = #externalMacro(
    module: "OpticsMacros",
    type: "InductiveMacro"
)
