// MARK: - FoldVisitor (private adapter)

/// FoldVisitor bridges the ergonomic fold(leaf:branch:(any)->R) overload to the visitor protocol.
/// Non-Sendable by design: lives within one synchronous fold call frame, never crosses actor
/// boundaries. `onBranch` stores `any InductiveCasePathElement<Root, Value>` — approved exception
/// (Plan 2.9 Global Constraints). `@escaping` on init params is required because stored closure
/// properties in a struct always escape — also an approved exception for this private adapter.
private struct FoldVisitor<Root, Value, R>: InductiveCasePathVisitor {
    let onLeaf: (InductiveCasePath.Leaf<Root, Value>) -> R
    let onBranch: (any InductiveCasePathElement<Root, Value>) -> R

    mutating func visitLeaf(_ leaf: InductiveCasePath.Leaf<Root, Value>) -> R {
        onLeaf(leaf)
    }

    mutating func visitBranch<Next, Tail: InductiveCasePathElement>(
        _ branch: InductiveCasePath.Branch<Root, Next, Tail>
    ) -> R where Tail.Root == Next, Tail.Value == Value {
        onBranch(branch)
    }
}

// MARK: - Ergonomic fold overload

public extension InductiveCasePathElement {
    /// Ergonomic catamorphism accepting a branch closure typed as `any InductiveCasePathElement`.
    ///
    /// Built on `accept` via `FoldVisitor`. Use this overload when the branch type is unknown
    /// at the call site. For allocation-free dispatch where the branch type is known, prefer
    /// the structural `fold(leaf:branch:(Self)->R)` overload or implement a custom visitor.
    func fold<R>(
        leaf: @escaping (InductiveCasePath.Leaf<Root, Value>) -> R,
        branch: @escaping (any InductiveCasePathElement<Root, Value>) -> R
    ) -> R {
        var v = FoldVisitor(onLeaf: leaf, onBranch: branch)
        return accept(&v)
    }
}
