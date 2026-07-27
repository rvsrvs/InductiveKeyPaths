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
