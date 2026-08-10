// MARK: - Optic protocol hierarchy

/// An optic that reads exactly one `Value` out of a `Root` (`GeneralizedAlgebraicDataTypes.md` §5.8).
///
/// `Getter` is the read-only base of the product-optic hierarchy. It carries no `Next` type parameter
/// — the protocols operate at the `(Root, Value)` level, while the concrete `Leaf`/`Branch` case
/// structs carry the inductive `Next` structure that drives the path algebra. ``InductiveKeyPath``'s
/// family conforms `Getter`.
public protocol Getter<Root, Value> {
    associatedtype Root
    associatedtype Value

    /// Reads the focused `Value` out of `root`.
    func get(_ root: Root) -> Value
}

/// A ``Getter`` that additionally writes and in-place modifies the focused `Value`
/// (`GeneralizedAlgebraicDataTypes.md` §5.8).
///
/// `Setter` refines ``Getter`` with the write side of a lawful lens: `set` replaces the focus and
/// `modify` transforms it in place. Both take `inout Root` and mutate along the optic's writable path.
public protocol Setter<Root, Value>: Getter {
    /// Writes `value` into `root` along this optic's writable path.
    func set(_ root: inout Root, to value: Value)
    /// Applies `f` to the focused `Value` in place.
    func modify(_ root: inout Root, _ f: (inout Value) -> Void)
}

/// A lawful read-write **lens** over a product type — a ``Getter`` and ``Setter``
/// (`GeneralizedAlgebraicDataTypes.md` §5.8).
///
/// `Lens` adds no requirements beyond ``Setter``; it names the product-optic capability so a caller
/// can bind to `any Lens<Root, Value>`. ``InductiveWritableKeyPath``'s family conforms `Lens`.
public protocol Lens<Root, Value>: Setter {}

/// A **traversal** over a product or collection type — an optic that focuses on zero or more
/// `Value` elements reachable from a `Root` (`GeneralizedAlgebraicDataTypes.md` §5.8).
///
/// `Traversal` is the fan-out optic that generalises both lenses (exactly one focus) and prisms
/// (zero or one focus) to zero-or-more foci. The read side uses a zero-heap CPS visitor (`forEach`)
/// rather than an allocating `getAll` — this preserves the stack-only invariant (D1) and Embedded
/// compatibility. The write sides (`setAll`, `over`) take `inout Root`.
///
/// `InductiveTraversal.Leaf`/`Branch` are the canonical conformers; `InductiveWritableKeyPath`'s
/// family also conforms, establishing that every lens is a traversal with exactly one focus.
///
/// ### Traversal laws (T1–T4)
///
/// A lawful `Traversal` conformance satisfies these four laws (stated in terms of a
/// `capture` helper that collects foci into a local `[Value]` array via `forEach`):
///
/// - **T1 (Identity on foci):** `capture(setAll(root, capture(root))) == capture(root)` —
///   setting every focus back to its current value leaves the observable foci unchanged.
/// - **T2 (Idempotency):** `setAll(setAll(root, vs), vs) == setAll(root, vs)` — `setAll`
///   applied twice with the same values is equal to applying it once.
/// - **T3 (Cardinality preservation):** `capture(setAll(root, values)).count == values.count` —
///   after `setAll` the number of foci equals the number of supplied values.
/// - **T4 (Roundtrip):** `capture(setAll(root, values)) == values` — `setAll` followed by
///   `capture` recovers the supplied values exactly.
///
/// `InductiveTraversalLawTests` verifies T1–T4 for both `Leaf` and `Branch`.
public protocol Traversal<Root, Value> {
    associatedtype Root
    associatedtype Value
    /// Visits every `Value` focus reachable from `root` in definition order.
    func forEach(_ root: Root, _ body: (Value) -> Void)
    /// Replaces every `Value` focus in `root` with the corresponding element of `values`.
    func setAll(_ root: inout Root, _ values: [Value])
    /// Applies `f` to every `Value` focus in `root` in place.
    func over(_ root: inout Root, _ f: (inout Value) -> Void)
}
