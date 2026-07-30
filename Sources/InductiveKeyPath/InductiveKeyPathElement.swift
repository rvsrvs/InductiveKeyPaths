import TypeFamilies

// MARK: - KeyPathOperations

/// The observable operations of the inductive key-path family: the composed `keyPath`, the
/// cut-eliminated `componentKeyPaths`, and the `match` discriminator.
///
/// This is the `operations:` protocol the generated ``InductiveKeyPath/Induction`` refines (see the
/// ``GADT(namespace:operations:witness:)`` macro). The bare `Signature` spec enum carries only its
/// cases; these family-wide requirements live here, so every generated case struct inherits them and
/// any `some InductiveKeyPathElement` reads them generically. ``BorrowedWitness`` gives the whole
/// family a zero-heap `withBorrowedWitness` entry point over exactly these requirements — the shape
/// the `BorrowedWitnessExamples` call sites invoke.
@BorrowedWitness
public protocol KeyPathOperations<Root, Value>: ComponentPathReflecting, Sendable, Hashable, Equatable {
    associatedtype Root
    associatedtype Value

    /// The fully composed key path from `Root` to `Value`.
    var keyPath: KeyPath<Root, Value> { get }
    /// Property names in root-to-value order; identity hops (`\.self`) are cut-eliminated.
    ///
    /// Restated from ``TypeFamilies/ComponentPathReflecting`` so the ``BorrowedWitness`` surface still
    /// exposes it in the generated vtable; the refinement supplies the shared algebra bound (D4).
    ///
    /// - Note: This restatement is **not** `#if !EMBEDDED_SWIFT`-gated even though the `[String]`
    ///   normal form is heap-backed (Plan
    ///   `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk`, D3). The `@BorrowedWitness`
    ///   macro reads protocol members syntactically and does not evaluate `#if`, so a gated member is
    ///   dropped from the generated vtable in *every* build. The gate lives on the base
    ///   ``TypeFamilies/ComponentPathReflecting`` requirement and on the concrete `[String]` witnesses
    ///   and algebra instead; the borrowed-witness family is itself outside the embedded path.
    var componentKeyPaths: [String] { get }
    /// The GADT constructor discriminator (`.leaf` for a single-hop leaf, `.branch` otherwise).
    var match: InductiveKeyPath.Match { get }
}

// MARK: - InductiveKeyPathElement

/// The element protocol of the inductive key-path family — the generated
/// ``InductiveKeyPath/Induction`` family bound.
///
/// `@GADT(operations: KeyPathOperations.self)` generates `InductiveKeyPath.Induction`, which refines
/// ``KeyPathOperations`` (the observable operations) and ``TypeFamilies/InductiveElement`` and adds
/// the `match`/`fold`/`accept` induction scaffolding. This typealias preserves the historical
/// `InductiveKeyPathElement` spelling used across the algebra, visitor, and macro surface.
public typealias InductiveKeyPathElement = InductiveKeyPath.Induction
