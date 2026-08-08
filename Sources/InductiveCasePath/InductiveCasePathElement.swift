import TypeFamilies

// MARK: - CasePathOperations

/// The observable operations of the inductive case-path family: the cut-eliminated
/// the `components` hop-ID sequence, the `match` discriminator, heterogeneous `isEqual(to:)`, and the optic's
/// `preview`/`review` pair.
///
/// This is the `operations:` protocol the generated ``InductiveCasePath/Induction`` refines (see the
/// ``GADT(namespace:operations:witness:)`` macro). The bare `Signature` spec enum carries only its
/// cases; these family-wide requirements live here, so every generated case struct inherits them and
/// any `some InductiveCasePathElement` reads them generically. ``BorrowedWitness`` gives the family a
/// zero-heap `withBorrowedWitness` entry point over exactly these requirements.
///
/// Equality is heterogeneous: `isEqual(to:)` permits cross-constructor comparison (the concrete
/// structs are also `Equatable`/`Hashable`, but the protocol is not). The requirement uses an
/// explicit generic parameter rather than `any` so the call site is specialised without
/// existential boxing.
@BorrowedWitness
public protocol CasePathOperations<Root, Value> {
    associatedtype Root
    associatedtype Value
    /// The structural hop-ID sequence for this path, providing a zero-heap identity walk.
    associatedtype Components: HopSequence
    /// The structural hop-ID sequence for this path instance.
    var components: Components { get }

    /// The GADT constructor discriminator (`.leaf` for a single-hop leaf, `.branch` otherwise).
    var match: InductiveCasePath.Match { get }

    /// Heterogeneous structural equality across constructors of the same `Root`/`Value`.
    ///
    /// The explicit generic parameter avoids existential boxing: the caller passes the concrete
    /// `Other` type directly, and Swift specialises the call at the static call site. See
    /// design bug a2b3229 for the cross-family consistency rationale.
    func isEqual<Other: InductiveCasePathElement>(to other: Other) -> Bool
        where Other.Root == Root, Other.Value == Value

    /// Attempts to extract a `Value` from `root` along this case path (the optic's `preview`).
    func preview(_ root: Root) -> Value?

    /// Embeds a `Value` back into a `Root` along this case path (the optic's `review`).
    func review(_ value: Value) -> Root
}

// MARK: - InductiveCasePathElement

/// The element protocol of the inductive case-path family — the generated
/// ``InductiveCasePath/Induction`` family bound.
///
/// `@GADT(operations: CasePathOperations.self)` generates `InductiveCasePath.Induction`, which refines
/// ``CasePathOperations`` (the observable operations) and ``TypeFamilies/InductiveElement`` and adds
/// the `match`/`fold`/`accept` induction scaffolding. This typealias preserves the historical
/// `InductiveCasePathElement` spelling used across the algebra, visitor, and macro surface.
public typealias InductiveCasePathElement = InductiveCasePath.Induction
