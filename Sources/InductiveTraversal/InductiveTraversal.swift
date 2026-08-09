@_exported import KeyPathAlgebra
import TypeFamilies

// MARK: - InductiveTraversal namespace

/// Caseless namespace enum for the GADT traversal family — the fan-out optic that focuses on
/// zero-or-more ``Value`` elements reachable from a given ``Root``.
///
/// `@GADT` generates the family scaffolding as peers into this namespace: the `Induction` family
/// bound, the `Match` discriminator, the `Visitor` protocol, and the `Leaf`/`Branch` case structs.
/// A `Leaf` step navigates directly to a `[Value]` array field; a `Branch` step navigates through
/// a product field and delegates to a recursive tail. Construct traversal paths with
/// `InductiveTraversal.Leaf`/`InductiveTraversal.Branch` (or the `@Traversal` / `#inductiveTraversal`
/// macros) — typed, existential-free, stack-allocated.
public enum InductiveTraversal {
    /// The ADT spec — a bare case list. `leaf` is a direct traversal from `Root` to `[Value]`;
    /// `branch` is a first access from `Root` to an intermediate `Next`, followed by the recursive
    /// tail (marked ``TypeFamilies/Inductive``, which `@GADT` lifts to a constrained generic tail
    /// `Branch<Root, Next, Tail>` with `Value == Tail.Value`). `operations:` names
    /// ``TraversalOperations`` — the protocol the generated `Induction` refines — so the structural
    /// `components`, `forEach`, and `match` are family-wide.
    @GADT(namespace: InductiveTraversal.self, operations: TraversalOperations.self)
    public enum Signature<Root, Next, Value> {
        case leaf(step: WritableKeyPath<Root, [Value]>)
        case branch(step: WritableKeyPath<Root, Next>, tail: Inductive<Next, Value>)
    }
}

/// A type-erased alias for any `InductiveTraversal.Induction` with the given `Root` and `Value`.
///
/// Use `InductiveTraversalElement<Root, Value>` as a shorthand wherever an opaque traversal
/// over a `Root`/`Value` pair is needed without naming the concrete `Leaf` or `Branch` type.
/// The alias is an `Induction` value from the `@GADT`-generated family bound and therefore
/// satisfies `TraversalOperations`, `Sendable`, `Hashable`, and `Equatable` wherever the
/// underlying concrete type does.
public typealias InductiveTraversalElement<Root, Value> = InductiveTraversal.Induction<Root, Value>
