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
/// because it takes a parameter it is a legal `func` and coding-standards §2.3 does not apply. The
/// base is `Copyable`: the read-only entry point pins `self`, which a `~Copyable` borrowed `self`
/// cannot do (Plan 2.14 Phase 1 verdict / OQ1).
public protocol BorrowedWitnessProviding {
    /// The `~Copyable, ~Escapable` borrowed witness a generated peer supplies.
    associatedtype BorrowedWitness: ~Copyable & ~Escapable
    /// Binds an already-pinned pointer to the borrowed witness; supplied by the generated peer.
    @_lifetime(borrow ptr)
    func _makeBorrowedWitness(_ ptr: UnsafeRawPointer) -> BorrowedWitness
}

public extension BorrowedWitnessProviding {
    /// Scoped read-only access to the borrowed witness. Pins `self`, hands the pinned pointer to the
    /// generated primitive, and passes the resulting `~Escapable` witness to `body`; the witness is
    /// structurally prevented from outliving the closure.
    func withBorrowedWitness<R>(
        _ body: (borrowing BorrowedWitness) -> R
    ) -> R {
        withUnsafePointer(to: self) { ptr in
            body(_makeBorrowedWitness(UnsafeRawPointer(ptr)))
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
public protocol InductiveElement {}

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
/// - Note: The stored child is `any InductiveElement`, a confined existential (a documented
///   exception per Plan 2.13 D1). It is confined to the ADT/marker erased-view path and does
///   not appear in the generated case structs, which stay stack-allocated and existential-free.
public struct Inductive<each Index> {
    /// The erased inductive child carried at this slot, making the spec enum runtime-walkable.
    public let child: any InductiveElement

    /// Wraps an inductive child as the erased carrier for this slot.
    public init(_ child: any InductiveElement) {
        self.child = child
    }
}
