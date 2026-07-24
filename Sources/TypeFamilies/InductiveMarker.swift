//
//  InductiveMarker.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 7/24/26.
//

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
