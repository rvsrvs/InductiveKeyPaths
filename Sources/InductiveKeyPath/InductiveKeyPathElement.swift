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

    var match: InductiveKeyPath.Match<Root, Value> { get }
}

public extension InductiveKeyPathElement {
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
