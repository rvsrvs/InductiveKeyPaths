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

/// Namespace-agnostic base that every macro-generated `Induction` protocol refines.
///
/// Each `@GADT`-generated `Induction` protocol refines this base, giving the six families a shared,
/// namespace-agnostic bound. The base carries no storage of its own — the ``Inductive`` marker that
/// once stored an erased `any (InductiveElement & Copyable)` child is now a fieldless phantom, so no
/// existential is ever formed over this protocol.
///
/// - Note: This is one of three similarly named roles. ``Inductive`` is the *marker* written
///   in a `@GADT` spec enum; a generated `Induction` protocol is the per-namespace *family
///   bound*; `InductiveElement` (this protocol) is the shared base both refine.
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
/// tail on the generated case struct. The marker stores nothing at runtime — it never carries a
/// child value (see the fieldless-phantom note below); the walkable structure is the generated
/// case struct's concrete `Tail`, not any erased payload on the marker.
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
/// The marker is a **fieldless phantom** (Plan `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk`,
/// D1): it stores nothing and is never instantiated. Its sole job is to signal the recursive slot to
/// the macro syntactically. The former stored `child: any (InductiveElement & Copyable)` existential
/// was dead code — constructed and read nowhere — and dragged in the Plan 3.1 D3 split-base
/// confinement machinery; removing the field removes the only reason that machinery existed.
public struct Inductive<each Index> {}
