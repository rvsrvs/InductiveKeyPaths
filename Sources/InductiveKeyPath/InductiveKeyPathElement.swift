import TypeFamilies

// MARK: - KeyPathOperations

/// The observable operations of the inductive key-path family: the composed `keyPath`, the
/// zero-heap `components` hop-ID sequence, and the `match` discriminator.
///
/// This is the `operations:` protocol the generated ``InductiveKeyPath/Induction`` refines (see the
/// ``GADT(namespace:operations:witness:)`` macro). The bare `Signature` spec enum carries only its
/// cases; these family-wide requirements live here, so every generated case struct inherits them and
/// any `some InductiveKeyPathElement` reads them generically. ``BorrowedWitness`` gives the whole
/// family a zero-heap `withBorrowedWitness` entry point over exactly these requirements — the shape
/// the `BorrowedWitnessExamples` call sites invoke.
@BorrowedWitness
public protocol KeyPathOperations<Root, Value>: Sendable, Hashable, Equatable {
    associatedtype Root
    associatedtype Value
    /// The zero-heap hop-ID sequence for this path.
    associatedtype Components: HopSequence
    /// The hop-ID sequence for this path instance.
    var components: Components { get }

    /// The fully composed key path from `Root` to `Value`.
    var keyPath: KeyPath<Root, Value> { get }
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
