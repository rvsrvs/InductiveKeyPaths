import TypeFamilies

// MARK: - CasePathOperations

/// The observable operations of the inductive case-path family: the cut-eliminated
/// `componentKeyPaths`, the `match` discriminator, heterogeneous `isEqual(to:)`, and the optic's
/// `preview`/`review` pair.
///
/// This is the `operations:` protocol the generated ``InductiveCasePath/Induction`` refines (see the
/// ``GADT(namespace:operations:witness:)`` macro). The bare `Signature` spec enum carries only its
/// cases; these family-wide requirements live here, so every generated case struct inherits them and
/// any `some InductiveCasePathElement` reads them generically. ``BorrowedWitness`` gives the family a
/// zero-heap `withBorrowedWitness` entry point over exactly these requirements.
///
/// Equality is heterogeneous: `isEqual(to:)` permits cross-constructor comparison (the concrete
/// structs are also `Equatable`/`Hashable`, but the protocol is not, so existentials compare via
/// `isEqual`).
@BorrowedWitness
public protocol CasePathOperations<Root, Value> {
    associatedtype Root
    associatedtype Value

    #if !EMBEDDED_SWIFT
        /// Cut-eliminated component path names (heap `[String]` normal form).
        ///
        /// Restated so the ``BorrowedWitness`` vtable still sees the member. Gated like the heap
        /// normal form elsewhere; safe now that `@BorrowedWitness` evaluates `#if` via the pure
        /// `activeFlags` evaluator. (`CasePathOperations` does not refine `ComponentPathReflecting`
        /// but uses the same restatement gate as the KeyPath ops protocols.)
        var componentKeyPaths: [String] {
            get
        }
    #endif

    /// The GADT constructor discriminator (`.leaf` for a single-hop leaf, `.branch` otherwise).
    var match: InductiveCasePath.Match { get }

    /// Heterogeneous structural equality across constructors of the same `Root`/`Value`.
    func isEqual(to other: any InductiveCasePathElement<Root, Value>) -> Bool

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
