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
    #if !EMBEDDED_SWIFT
        /// Property names in root-to-value order; identity hops (`\.self`) are cut-eliminated.
        ///
        /// Restated from ``TypeFamilies/ComponentPathReflecting`` so the ``BorrowedWitness`` vtable still
        /// sees the member. Gated like the base heap `[String]` normal form; safe now that
        /// `@BorrowedWitness` evaluates `#if` via the pure `activeFlags` evaluator.
        var componentKeyPaths: [String] {
            get
        }
    #endif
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
