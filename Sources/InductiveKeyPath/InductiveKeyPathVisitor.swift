// MARK: - InductiveKeyPathVisitor

/// The visitor protocol of the inductive key-path family — the generated `InductiveKeyPath.Visitor`.
///
/// `@GADT` generates `InductiveKeyPath.Visitor` with `visitLeaf`/`visitBranch` requirements and wires
/// the static-dispatch `accept` on each case struct. This typealias preserves the historical
/// `InductiveKeyPathVisitor` spelling used across the family's `fold`/`accept` surface.
///
/// Implement `visitLeaf` and `visitBranch` to eliminate a value of any `InductiveKeyPathElement`
/// without heap allocation. The compiler monomorphizes `visitBranch` per `(V, Next, Tail)` triple,
/// giving static dispatch with no existential overhead:
///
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
public typealias InductiveKeyPathVisitor = InductiveKeyPath.Visitor
