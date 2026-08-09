// MARK: - @Traversal (property annotation)

/// Generates fan-out traversal optic scaffolding from a stored array property.
///
/// Apply to a stored `var` property of type `[Element]` (or `Array<Element>`) to generate two
/// peer declarations at the struct scope:
///
/// - **Hop token:** `public enum {PropertyName}Hop {}` — zero-byte type whose `ObjectIdentifier`
///   serves as a cross-family hop identity token (used in Phase 5 `isSuperpath`/`isSubpath`).
/// - **DependentTypes conformance:** `public struct {PropertyName}Path: DependentTypes { … }` —
///   a dependent-type index whose `value` is an `InductiveTraversal.Leaf<Root, Element>` anchored
///   at `\Root.propertyName`.
///
/// The root type is inferred from the enclosing struct's name.
///
/// Usage:
///
///     struct Organization {
///         @Traversal var members: [Member]
///     }
///
/// The macro generates (at struct scope):
///
///     public enum MembersHop {}
///     public struct MembersPath: DependentTypes {
///         public static let value = InductiveTraversal.Leaf(step: \Organization.members)
///     }
///
/// The `value` is an `InductiveTraversal.Leaf<Organization, Member>` — a stack-allocated,
/// existential-free traversal that visits every `Member` in `Organization.members`.
@attached(peer, names: arbitrary)
public macro Traversal() = #externalMacro(module: "OpticsMacros", type: "TraversalMacro")

// MARK: - #inductiveTraversal

/// Constructs an inductive traversal from a composed writable key path literal that focuses on
/// an array field — the fan-out parallel to ``inductiveWritable(_:)``.
///
/// Returns the concrete GADT struct `InductiveTraversal.Leaf<Root, Value>` for a single-hop path
/// `\Root.members` where `members: [Value]`. The returned value conforms to the `Traversal`
/// protocol and supports `forEach`, `setAll`, and `over` without heap allocation.
///
///     let t = #inductiveTraversal(\Organization.members)
///     // t: InductiveTraversal.Leaf<Organization, Member>
///
/// This is a distinctly-named term-former (not an overload of `#inductive` or `#inductiveWritable`)
/// because overloading a `@freestanding(expression)` macro name defeats Swift's type-directed
/// re-expansion (D6). A distinct name keeps all other term-formers byte-for-byte unchanged.
///
/// The key path literal must have an explicit root type and the focused property must be of type
/// `[Value]`. Only single-hop paths are supported in Phase 4.
@freestanding(expression)
public macro inductiveTraversal<Root, Value>(
    _ keyPath: WritableKeyPath<Root, [Value]>
) -> InductiveTraversal.Leaf<Root, Value> =
    #externalMacro(module: "OpticsMacros", type: "InductiveTraversalMacro")
