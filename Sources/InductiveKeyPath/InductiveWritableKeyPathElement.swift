import TypeFamilies

// MARK: - WritableKeyPathOperations

/// The observable operations of the inductive writable key-path family: the composed writable
/// `keyPath`, the cut-eliminated `componentKeyPaths`, the `match` discriminator, and the read-side
/// `get`.
///
/// This is the `operations:` protocol the generated ``InductiveWritableKeyPath/Induction`` refines
/// (see the ``GADT(namespace:operations:witness:)`` macro). The bare `Signature` spec enum carries
/// only its cases; these family-wide requirements live here, so every generated case struct inherits
/// them and any `some InductiveWritableKeyPathElement` reads them generically. ``BorrowedWitness``
/// gives the whole family a zero-heap `withBorrowedWitness` entry point over exactly these
/// requirements.
///
/// The write-side operations `set`/`modify` take `inout Root` and so cannot appear in a
/// ``BorrowedWitness`` vtable (a borrowed witness holds an immutable `UnsafeRawPointer`); they are
/// supplied as concrete methods on the generated `Leaf`/`Branch` and exposed through the
/// `Getter`/`Setter`/`Lens` hierarchy (Phase 2).
@BorrowedWitness
public protocol WritableKeyPathOperations<Root, Value>: ComponentPathReflecting, Sendable, Hashable, Equatable {
    associatedtype Root
    associatedtype Value

    /// The fully composed writable key path from `Root` to `Value`.
    var keyPath: WritableKeyPath<Root, Value> { get }
    /// Property names in root-to-value order; identity hops (`\.self`) are cut-eliminated.
    ///
    /// Restated from ``TypeFamilies/ComponentPathReflecting`` so the ``BorrowedWitness`` surface still
    /// exposes it in the generated vtable; the refinement supplies the shared algebra bound (D4). Not
    /// `#if !EMBEDDED_SWIFT`-gated: the `@BorrowedWitness` macro does not evaluate `#if`, so a gated
    /// member would drop from the vtable in every build; the gate lives on the base
    /// ``TypeFamilies/ComponentPathReflecting`` requirement and the concrete `[String]` witnesses.
    var componentKeyPaths: [String] { get }
    /// The GADT constructor discriminator (`.leaf` for a single-hop leaf, `.branch` otherwise).
    var match: InductiveWritableKeyPath.Match { get }
    /// Reads the focused `Value` out of `root`.
    func get(_ root: Root) -> Value
}

// MARK: - InductiveWritableKeyPathElement

/// The element protocol of the inductive writable key-path family — the generated
/// ``InductiveWritableKeyPath/Induction`` family bound.
///
/// `@GADT(operations: WritableKeyPathOperations.self)` generates
/// `InductiveWritableKeyPath.Induction`, which refines ``WritableKeyPathOperations`` (the observable
/// operations) and ``TypeFamilies/InductiveElement`` and adds the `match`/`fold`/`accept` induction
/// scaffolding. This typealias mirrors the read-only family's `InductiveKeyPathElement` spelling
/// used across the algebra, visitor, and macro surface.
public typealias InductiveWritableKeyPathElement = InductiveWritableKeyPath.Induction

/// The visitor protocol of the inductive writable key-path family — the generated
/// `InductiveWritableKeyPath.Visitor`.
///
/// `@GADT` generates only the namespaced `InductiveWritableKeyPath.Visitor`; this typealias mirrors
/// the read-only family's hand-written `InductiveKeyPathVisitor = InductiveKeyPath.Visitor` so the
/// un-namespaced spelling is available across the family's `fold`/`accept` surface.
public typealias InductiveWritableKeyPathVisitor = InductiveWritableKeyPath.Visitor
