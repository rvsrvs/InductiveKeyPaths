import TypeFamilies

// MARK: - InductiveKeyPathElement

@BorrowedWitness
public protocol InductiveKeyPathElement<
    Root,
    Value
>: Sendable, Hashable, Equatable {
    associatedtype Root
    associatedtype Value
    associatedtype First

    var keyPath: KeyPath<Root, Value> { get }
    /// Property names extracted from Swift syntax at macro expansion time,
    /// in root-to-value order. Identity hops (`\.self`) are cut-eliminated.
    var componentKeyPaths: [String] { get }

    /// Returns an exhaustive match discriminator representing this path's GADT constructor.
    ///
    /// Use `switch element.match { case .leaf: … case .branch: … }` for exhaustive
    /// pattern matching without a `default` clause.
    var match: InductiveKeyPath.Match { get }

    /// Catamorphism (fold) over the two GADT constructors.
    ///
    /// Dispatches to `leaf` when this element is a `Leaf`, or to `branch` when it is a
    /// `Branch`. The branch arm receives the concrete `Self`.
    func fold<R>(
        leaf: (InductiveKeyPath.Leaf<Root, Value>) -> R,
        branch: (Self) -> R
    ) -> R

    /// Accepts a visitor, dispatching to `visitLeaf` or `visitBranch` with static dispatch.
    ///
    /// The compiler monomorphizes one copy per `(V, concrete Self)` pair — no heap allocation,
    /// no existential box. Implement this as a protocol requirement (not a default extension)
    /// to preserve the static-dispatch guarantee.
    func accept<V: InductiveKeyPathVisitor>(_ visitor: inout V) -> V.Result
        where V.Root == Root, V.Value == Value
}
