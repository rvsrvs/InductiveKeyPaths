import TypeFamilies

// MARK: - KeyPathOperations

/// The observable operations of the inductive key-path family: the composed `keyPath`, the
/// zero-heap `components` hop-ID sequence, the `match` discriminator, and heterogeneous
/// `isEqual(to:)` for cross-constructor structural comparison.
///
/// This is the `operations:` protocol the generated ``InductiveKeyPath/Induction`` refines (see the
/// ``GADT(namespace:operations:witness:)`` macro). The bare `Signature` spec enum carries only its
/// cases; these family-wide requirements live here, so every generated case struct inherits them and
/// any `some InductiveKeyPathElement` reads them generically. ``BorrowedWitness`` gives the whole
/// family a zero-heap `withBorrowedWitness` entry point over exactly these requirements — the shape
/// the `BorrowedWitnessExamples` call sites invoke.
///
/// `isEqual(to:)` mirrors the ``CasePathOperations`` requirement so both families obey the same
/// symmetry and reflexivity contract. The explicit generic parameter avoids existential boxing:
/// the caller passes the concrete `Other` type directly, and Swift specialises the call at the
/// static call site. See design bug a2b3229c for the cross-family consistency rationale.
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

    /// Concrete-type equality between elements of the same `Root`/`Value` family.
    ///
    /// The explicit generic parameter avoids existential boxing: the caller passes the concrete
    /// `Other` type directly, and Swift specialises the call at the static call site.
    ///
    /// - Important: This is **same-static-type equality**, not structural equality across
    ///   differently-constructed paths. The implementation casts `other as? Self`; if the cast
    ///   fails (e.g. `Leaf` vs `Branch` with the same `Root`/`Value`) it returns `false`.
    ///   For structural (hop-sequence) comparison across any constructor, use `~=` or compare
    ///   `self.components` and `other.components` via `HopSequence`.
    func isEqual<Other: InductiveKeyPathElement>(to other: Other) -> Bool
        where Other.Root == Root, Other.Value == Value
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
