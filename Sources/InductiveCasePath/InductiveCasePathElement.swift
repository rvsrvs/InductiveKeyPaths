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

    var match: InductiveCasePath.Match<Root, Value> { get }

    func isEqual(to other: any InductiveCasePathElement<Root, Value>) -> Bool

    func preview(_ root: Root) -> Value?

    func review(_ value: Value) -> Root
}

public extension InductiveCasePathElement {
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
