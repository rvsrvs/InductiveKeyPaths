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

    /// Returns an exhaustive match enum representing this path's GADT constructor.
    ///
    /// Use `switch element.match { case .leaf: … case .branch: … }` for exhaustive
    /// pattern matching without a `default` clause. The `Next` type parameter of a
    /// branch is erased to `any InductiveCasePathElement<Root, Value>`.
    var match: InductiveCasePath.Match<Root, Value> { get }

    func isEqual(to other: any InductiveCasePathElement<Root, Value>) -> Bool

    func preview(_ root: Root) -> Value?

    func review(_ value: Value) -> Root
}

public extension InductiveCasePathElement {
    /// Catamorphism (fold) over the two GADT constructors.
    ///
    /// Dispatches to `leaf` when this element is a `Leaf`, or to `branch` when it is a
    /// `Branch`. The `Next` type is erased to `any InductiveCasePathElement<Root, Value>`.
    ///
    /// - Parameters:
    ///   - leaf: Closure invoked with the concrete `Leaf<Root, Value>` when the path is a single hop.
    ///   - branch: Closure invoked with the erased branch element when the path has multiple hops.
    /// - Returns: The value produced by whichever closure fires.
    func fold<R>(
        leaf: (InductiveCasePath.Leaf<Root, Value>) -> R,
        branch: (any InductiveCasePathElement<Root, Value>) -> R
    ) -> R {
        switch match {
            case let .leaf(l): leaf(l)
            case let .branch(b): branch(b)
        }
    }
}
