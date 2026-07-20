// MARK: - InductiveKeyPathVisitor

/// A visitor that can eliminate a value of any `InductiveKeyPathElement` without heap allocation.
///
/// Implement `visitLeaf` and `visitBranch` to handle each GADT constructor directly.
/// The compiler monomorphizes `visitBranch` per `(V, Next, Tail)` triple, giving static
/// dispatch with no existential overhead.
///
/// Pair with `accept` on `InductiveKeyPathElement` to dispatch:
/// ```swift
/// struct ComponentPrinter: InductiveKeyPathVisitor {
///     typealias Root = MyRoot
///     typealias Value = MyValue
///     typealias Result = Void
///     mutating func visitLeaf(_ leaf: InductiveKeyPath.Leaf<MyRoot, MyValue>) {
///         print(leaf.componentKeyPaths)
///     }
///     mutating func visitBranch<Next, Tail: InductiveKeyPathElement>(
///         _ branch: InductiveKeyPath.Branch<MyRoot, Next, Tail>
///     ) where Tail.Root == Next, Tail.Value == MyValue {
///         print(branch.componentKeyPaths)
///     }
/// }
/// ```
public protocol InductiveKeyPathVisitor {
    associatedtype Root
    associatedtype Value
    associatedtype Result

    mutating func visitLeaf(
        _ leaf: InductiveKeyPath.Leaf<Root, Value>
    ) -> Result

    mutating func visitBranch<Next, Tail: InductiveKeyPathElement>(
        _ branch: InductiveKeyPath.Branch<Root, Next, Tail>
    ) -> Result where Tail.Root == Next, Tail.Value == Value
}
