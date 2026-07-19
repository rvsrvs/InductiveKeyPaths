import TypeFamilies

// MARK: - InductiveKeyPathElement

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

    /// Returns an exhaustive match enum representing this path's GADT constructor.
    ///
    /// Use `switch element.match { case .leaf: … case .branch: … }` for exhaustive
    /// pattern matching without a `default` clause. The `Next` type parameter of a
    /// branch is erased to `any InductiveKeyPathElement<Root, Value>`.
    var match: InductiveKeyPath.Match<Root, Value> { get }
}

public extension InductiveKeyPathElement {
    /// Catamorphism (fold) over the two GADT constructors.
    ///
    /// Dispatches to `leaf` when this element is a `Leaf`, or to `branch` when it is a
    /// `Branch`. The `Next` type is erased to `any InductiveKeyPathElement<Root, Value>`.
    ///
    /// - Parameters:
    ///   - leaf: Closure invoked with the concrete `Leaf<Root, Value>` when the path is a single hop.
    ///   - branch: Closure invoked with the erased branch element when the path has multiple hops.
    /// - Returns: The value produced by whichever closure fires.
    func fold<R>(
        leaf: (InductiveKeyPath.Leaf<Root, Value>) -> R,
        branch: (any InductiveKeyPathElement<Root, Value>) -> R
    ) -> R {
        switch match {
            case let .leaf(l): leaf(l)
            case let .branch(b): branch(b)
        }
    }
}
