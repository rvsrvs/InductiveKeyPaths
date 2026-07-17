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
) -> InductiveKeyPath<Root, Next, Value> = #externalMacro(module: "OpticsMacros", type: "InductiveMacro")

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
    module: "OpticsMacros",
    type: "AnyInductiveKeyPathMacro"
)
