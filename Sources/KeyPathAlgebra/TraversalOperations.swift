// MARK: - TraversalOperations

/// The observable operations of the inductive traversal family: the structural hop-ID sequence and a
/// stack-safe `forEach` that visits every `Value` reachable from a given `Root`.
///
/// This is the `operations:` protocol that `InductiveTraversal.Induction` will refine (Plan 4). The
/// bare `Signature` spec enum and `InductiveTraversal.Match` are declared in Plan 4 alongside the
/// full traversal interface — only the shared protocol surface lives here so the `KeyPathAlgebra`
/// module can forward-reference it.
///
/// - `getAll(_:) -> [Value]` is intentionally omitted: it heap-allocates and violates the
///   stack-only invariant. Plan 4 provides the zero-heap CPS alternative via
///   `InductiveTraversal.Match` and `forEach`.
/// - `match` and the `InductiveTraversal.Match` discriminated union are Plan 4 additions.
/// - `setAll(_:_:)` and `over(_:_:)` take `inout Root` and therefore cannot appear in a
///   ``BorrowedWitness`` vtable (a borrowed witness holds an immutable `UnsafeRawPointer`); they are
///   declared in ``MutableTraversalOperations`` and supplied as concrete methods on the generated
///   `Leaf`/`Branch` only (same pattern as `WritableKeyPathOperations`).
@BorrowedWitness
public protocol TraversalOperations<Root, Value>: Sendable, Hashable, Equatable {
    associatedtype Root
    associatedtype Value
    /// The structural hop-ID sequence for this traversal, providing a zero-heap identity walk.
    associatedtype Components: HopSequence
    /// The structural hop-ID sequence for this traversal instance.
    var components: Components { get }
    /// Visits every `Value` reachable from `root` in definition order.
    func forEach(_ root: Root, _ body: (Value) -> Void)
}

// MARK: - MutableTraversalOperations

/// The mutation-side operations of the inductive traversal family.
///
/// `setAll(_:_:)` and `over(_:_:)` take `inout Root` and so cannot appear in a ``BorrowedWitness``
/// vtable. They are declared here (no `@BorrowedWitness`) and satisfied by concrete extensions on the
/// generated `Leaf`/`Branch`. A `Branch` extension is conditioned on `Tail: MutableTraversalOperations`
/// so that recursive delegation compiles without requiring the requirement to live on the
/// ``TraversalOperations`` family-bound protocol.
public protocol MutableTraversalOperations<Root, Value>: TraversalOperations {
    /// Replaces every `Value` focus in `root` with the corresponding element of `values`.
    ///
    /// The cardinality contract is conformer-specific: traversal conformers
    /// (`InductiveTraversal.Leaf`/`Branch`) perform a wholesale array assignment and accept
    /// any count; lens conformers (`InductiveWritableKeyPath.Leaf`/`Branch`) have exactly one
    /// focus and trigger an unconditional `precondition` on count mismatch.
    func setAll(_ root: inout Root, _ values: [Value])
    /// Applies `f` to every `Value` focus in `root` in place.
    func over(_ root: inout Root, _ f: (inout Value) -> Void)
}
