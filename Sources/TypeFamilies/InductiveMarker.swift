//
//  InductiveMarker.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 7/24/26.
//

/// Witness-generation mode for `@GADT`.
///
/// Selects whether the macro also emits borrowed-witness infrastructure alongside the induction
/// scaffolding:
/// - ``none`` (the default) — no witness peers; the plain `Induction`/`Match`/`Visitor`/per-case
///   scaffolding only.
/// - ``borrowed`` — reuses the borrowed-witness generator to emit zero-heap `*VTable`/`Borrowed*`
///   peers, with the generated `Induction` refining ``BorrowedWitnessProviding`` so the
///   `withBorrowedWitness` entry point is delivered through a base default.
/// - ``copyable`` — reserved; currently a signposted `notYetImplemented` diagnostic with no codegen.
///
/// The modes are mutually exclusive per family. The macro reads the written case name from its
/// attribute syntax (`witness: .borrowed`) and never evaluates the enum value.
public enum GADTWitness: Sendable {
    /// No witness peers (default).
    case none
    /// Reuse the borrowed-witness generator to emit `*VTable`/`Borrowed*` peers.
    case borrowed
    /// Reserved — emits a `notYetImplemented` diagnostic; no codegen yet.
    case copyable
}

/// Read-only borrowed-witness provider base every `@GADT(witness: .borrowed)`-generated `Induction`
/// refines.
///
/// Delivers the `withBorrowedWitness` entry point (the shape the five `BorrowedWitnessExamples` call
/// sites invoke) as a **default**, forwarding through a generated `_makeBorrowedWitness(_:)`
/// primitive each generated case struct supplies. A peer macro cannot emit an `extension`, so this
/// hand-written base carries the entry point the retired `@BorrowedWitness` extension role used to
/// emit (Plan 2.14 D1).
///
/// The default owns the `withUnsafePointer(to: self)` scoping — its result is the escapable `R`, so
/// the `~Escapable` witness never leaves the closure. The provider's primitive takes the
/// already-pinned pointer and binds it to the witness with a `@_lifetime(borrow ptr)` dependency;
/// because it takes a parameter it is a legal `func` and coding-standards §2.3 does not apply.
///
/// The base is `~Copyable & ~Escapable` (Plan 3.1 D4, repealing Plan 2.14 OQ1 finding #2). OQ1
/// concluded the base "must not be `~Copyable`" because `withUnsafePointer(to: self)` "cannot copy" a
/// `~Copyable` borrowed `self`; that finding was recorded against `.none` families that never use
/// `.borrowed`, so the constraint never applied. Widening the base to `~Copyable & ~Escapable`
/// *permits* the non-copyable `.borrowed` families while keeping the existing `Copyable & Escapable`
/// shipping conformers legal (both are subtypes of the suppressed form).
///
/// The `withBorrowedWitness` default pins a `borrowing self` via the `~Copyable`-generalized
/// `withUnsafePointer(to:)` overload, so no copy is required. `withUnsafePointer(to:)` has no
/// `~Escapable`-receiver overload, so the default is constrained to `Self: ~Copyable` — i.e. an
/// Escapable, `~Copyable` conformer. That is exactly the shape of a `.borrowed`-generated case
/// struct (Plan 3.1 D6: the case type is `~Copyable` and Escapable, hence returnable and pinnable);
/// the `~Escapable` region-scoping lives on the witness the default hands back, never on `self`.
public protocol BorrowedWitnessProviding: ~Copyable & ~Escapable {
    /// The `~Copyable, ~Escapable` borrowed witness a generated peer supplies.
    associatedtype BorrowedWitness: ~Copyable & ~Escapable
    /// Binds an already-pinned pointer to the borrowed witness; supplied by the generated peer.
    @_lifetime(borrow ptr)
    borrowing func _makeBorrowedWitness(_ ptr: UnsafeRawPointer) -> BorrowedWitness
}

public extension BorrowedWitnessProviding where Self: ~Copyable {
    /// Scoped read-only access to the borrowed witness. Pins `self`, hands the pinned pointer to the
    /// generated primitive, and passes the resulting `~Escapable` witness to `body`; the witness is
    /// structurally prevented from outliving the closure.
    borrowing func withBorrowedWitness<R>(
        _ body: (borrowing BorrowedWitness) -> R
    ) -> R {
        withUnsafePointer(to: self) { ptr in
            body(_makeBorrowedWitness(UnsafeRawPointer(ptr)))
        }
    }
}

/// Mutable-write borrowed-witness provider base every `@GADT(witness: .borrowed)`-generated
/// writable `Induction` refines — the setter-side mirror of ``BorrowedWitnessProviding`` (Plan
/// 3.1 D6, consumed by Phase 3).
///
/// Delivers the `withMutableBorrowedWitness` entry point as a **default**, pinning an exclusive
/// (`inout`) `self` via `withUnsafeMutablePointer(to:)` and forwarding through a generated
/// `_makeMutableBorrowedWitness(_:)` primitive each generated case struct supplies. The default owns
/// the pin — its result is the escapable `R`, so the `~Copyable & ~Escapable`
/// ``MutableBorrowedWitness`` never leaves the closure. This is SE-0519's `MutableRef` (exclusive
/// write, `~Copyable & ~Escapable`) to ``BorrowedWitnessProviding``'s `Ref` (shared read); the
/// `~Escapable` region-scoping lives on the transient witness, never on the (returnable, `~Copyable`)
/// case value the caller mutates.
public protocol MutableBorrowedWitnessProviding: ~Copyable & ~Escapable {
    /// The `~Copyable, ~Escapable` mutable borrowed witness a generated peer supplies.
    associatedtype MutableBorrowedWitness: ~Copyable & ~Escapable
    /// Binds an already-pinned mutable pointer to the mutable borrowed witness; supplied by the
    /// generated peer. It is `static`: the `withUnsafeMutablePointer(to: &self)` pin in the default
    /// already holds the exclusive access to `self`, so an instance primitive (even `borrowing`)
    /// would re-access `self` and overlap that exclusive borrow. The raw pointer passed in already
    /// aliases `self`'s storage, so no instance access is needed — all mutation flows through the
    /// returned witness's raw pointer.
    @_lifetime(borrow ptr)
    static func _makeMutableBorrowedWitness(_ ptr: UnsafeMutableRawPointer) -> MutableBorrowedWitness
}

public extension MutableBorrowedWitnessProviding where Self: ~Copyable {
    /// Scoped exclusive-write access to the mutable borrowed witness. Pins `&self`, hands the pinned
    /// mutable pointer to the generated primitive, and passes the resulting `~Escapable` witness to
    /// `body`; the witness is structurally prevented from outliving the closure.
    ///
    /// Like ``BorrowedWitnessProviding``, the default is constrained to `Self: ~Copyable` (an
    /// Escapable, `~Copyable` conformer) because `withUnsafeMutablePointer(to:)` has no
    /// `~Escapable`-receiver overload; the case type it pins is `~Copyable` and Escapable (Plan
    /// 3.1 D6), and the `~Escapable` region-scoping rides on the mutable witness, not on `self`.
    mutating func withMutableBorrowedWitness<R>(
        _ body: (borrowing MutableBorrowedWitness) -> R
    ) -> R {
        withUnsafeMutablePointer(to: &self) { ptr in
            body(Self._makeMutableBorrowedWitness(UnsafeMutableRawPointer(ptr)))
        }
    }
}

/// Namespace-agnostic base that every macro-generated `Induction` protocol refines,
/// so the ``Inductive`` carrier can store an erased child without naming a specific
/// namespace.
///
/// This base exists solely so the library-provided ``Inductive`` slot marker can hold an
/// erased child (`any InductiveElement`) while remaining namespace-agnostic. Each
/// `@GADT`-generated `Induction` protocol refines this base, so any generated case struct
/// is usable as an ``Inductive`` child regardless of which namespace it lives in.
///
/// - Note: This is one of three similarly named roles. ``Inductive`` is the *marker* written
///   in a `@GADT` spec enum; a generated `Induction` protocol is the per-namespace *family
///   bound*; `InductiveElement` (this protocol) is the shared base both refine and store.
///
/// The base is `~Copyable & ~Escapable` (Plan 3.1 D1 — a **widening**). Suppressing
/// `Copyable`/`Escapable` on the base *permits* non-copyable/non-escapable conformers without
/// forbidding the existing `Copyable & Escapable` ones: a `Copyable & Escapable` struct still
/// conforms to a `~Copyable & ~Escapable` protocol. Thus the shipping `.none` families continue to
/// conform unchanged while the `.borrowed` families gain the freedom to be non-copyable.
public protocol InductiveElement: ~Copyable & ~Escapable {}

/// Library-provided inductive-slot marker, written ONLY in a `@GADT` spec enum.
///
/// Its generic pack holds the induction indices of the slot (e.g. `Inductive<Next, Value>`);
/// the macro reads them from the written spelling to lift the slot to a constrained generic
/// tail on the generated case struct. At runtime it carries the erased child, making the spec
/// enum a walkable erased tree.
///
///     enum InductiveKeyPath {
///         @GADT(namespace: InductiveKeyPath.self)
///         enum Signature<Root, Next, Value>: KeyPathAccessing {
///             case leaf(KeyPath<Root, Value>)
///             case branch(step: KeyPath<Root, Next>, tail: Inductive<Next, Value>)
///         }
///     }
///
/// The `each Index` pack is intentionally **phantom**: it is a compile-time signal the macro
/// reads from the written spelling, not stored. Swift permits an unused pack parameter on a
/// type; a dead-parameter audit must not treat it as removable.
///
/// - Note: The stored child is `any (InductiveElement & Copyable)`, a confined existential (a
///   documented exception per Plan 2.13 D1). It is confined to the ADT/marker erased-view path and
///   does not appear in the generated case structs, which stay stack-allocated and existential-free.
///
/// `Inductive` stays `Copyable` (Plan 3.1 D3 **split-base fallback**). Widening
/// ``InductiveElement`` to `~Copyable & ~Escapable` (Plan 3.1 D1) means a bare `any InductiveElement`
/// existential is itself `~Copyable`; storing it would force `Inductive` to become `~Copyable`,
/// which breaks the shipping `.none` spec enums (`InductiveKeyPath.Signature` etc.) that embed
/// `Inductive<…>` as a `Copyable`-enum case payload. The Phase 0 gate locked the non-copyable
/// existential *carrier shape* in isolation, but that shape is incompatible with its embedding in the
/// shipping `Copyable` spec enums — the D3 primary is therefore not backward-compatible (Phase 1
/// build finding), and the fully specified split-base fallback applies: the erased carrier stays
/// `Copyable` by constraining its child to `any (InductiveElement & Copyable)`, and the non-copyable
/// `.borrowed`-generated families simply do not participate in this erased-carrier walk.
public struct Inductive<each Index> {
    /// The erased inductive child carried at this slot, making the spec enum runtime-walkable.
    public let child: any (InductiveElement & Copyable)

    /// Wraps an inductive child as the erased carrier for this slot.
    public init(_ child: any(InductiveElement & Copyable)) {
        self.child = child
    }
}
