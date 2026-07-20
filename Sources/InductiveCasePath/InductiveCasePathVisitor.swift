// MARK: - InductiveCasePathVisitor

/// A visitor that can eliminate a value of any `InductiveCasePathElement` without heap allocation.
///
/// Implement `visitLeaf` and `visitBranch` to handle each GADT constructor directly.
/// The compiler monomorphizes `visitBranch` per `(V, Next, Tail)` triple, giving static
/// dispatch with no existential overhead.
///
/// Pair with `accept` on `InductiveCasePathElement` to dispatch.
public protocol InductiveCasePathVisitor {
    associatedtype Root
    associatedtype Value
    associatedtype Result

    mutating func visitLeaf(
        _ leaf: InductiveCasePath.Leaf<Root, Value>
    ) -> Result

    mutating func visitBranch<Next, Tail: InductiveCasePathElement>(
        _ branch: InductiveCasePath.Branch<Root, Next, Tail>
    ) -> Result where Tail.Root == Next, Tail.Value == Value
}
