import TypeFamilies

// MARK: - InductiveCasePathElement

/// Base protocol for GADT-style case-path constructors.
///
/// Both concrete constructors (`InductiveCasePath.Leaf` and `InductiveCasePath.Branch`)
/// and the type-erased wrapper (`AnyInductiveCasePath`) conform to this protocol.
/// Equality is heterogeneous: `isEqual(to:)` permits cross-constructor comparison.
public protocol InductiveCasePathElement<Root, Value> {
    associatedtype Root
    associatedtype Value
    associatedtype First

    var componentKeyPaths: [String] { get }

    /// Returns an exhaustive match discriminator representing this path's GADT constructor.
    ///
    /// Use `switch element.match { case .leaf: … case .branch: … }` for exhaustive
    /// pattern matching without a `default` clause.
    var match: InductiveCasePath.Match { get }

    /// Catamorphism (fold) over the two GADT constructors.
    ///
    /// Dispatches to `leaf` when this element is a `Leaf`, or to `branch` when it is a
    /// `Branch`. The branch arm receives the concrete `Self`.
    func fold<R>(
        leaf: (InductiveCasePath.Leaf<Root, Value>) -> R,
        branch: (Self) -> R
    ) -> R

    /// Accepts a visitor, dispatching to `visitLeaf` or `visitBranch` with static dispatch.
    ///
    /// The compiler monomorphizes one copy per `(V, concrete Self)` pair — no heap allocation,
    /// no existential box. Implement this as a protocol requirement (not a default extension)
    /// to preserve the static-dispatch guarantee.
    func accept<V: InductiveCasePathVisitor>(_ visitor: inout V) -> V.Result
        where V.Root == Root, V.Value == Value

    func isEqual(to other: any InductiveCasePathElement<Root, Value>) -> Bool

    func preview(_ root: Root) -> Value?

    func review(_ value: Value) -> Root
}
