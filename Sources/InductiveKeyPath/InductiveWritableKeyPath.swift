import TypeFamilies

// MARK: - InductiveWritableKeyPath namespace

/// Caseless namespace enum for the GADT writable key-path family — the read-write **lens** parallel
/// to ``InductiveKeyPath``.
///
/// `@GADT` generates the family scaffolding as peers into this namespace: the `Induction` family
/// bound, the `Match` discriminator, the `Visitor` protocol, and the `Leaf`/`Branch` case structs.
/// It is the *same* `@GADT` construction as ``InductiveKeyPath``, over a
/// `WritableKeyPath<Root, Next>` step instead of a `KeyPath<Root, Next>` step. Construct paths with
/// `InductiveWritableKeyPath.Leaf`/`InductiveWritableKeyPath.Branch` (or the `@Lens` /
/// `#inductive(writable:)` macros) — typed, existential-free, stack-allocated.
public enum InductiveWritableKeyPath {
    /// The ADT spec — a bare case list. `leaf` is a single writable-property access from `Root` to
    /// `Value`; `branch` is a first writable access from `Root` to an intermediate `Next`, followed
    /// by the recursive tail (marked ``TypeFamilies/Inductive``, which `@GADT` lifts to a
    /// constrained generic tail `Branch<Root, Next, Tail>` with `Value == Tail.Value`).
    /// `operations:` names ``WritableKeyPathOperations`` — the protocol the generated `Induction`
    /// refines — so the composed `keyPath`, cut-eliminated `componentKeyPaths`, `match`, `get`, and
    /// the borrowed witness are family-wide.
    @GADT(namespace: InductiveWritableKeyPath.self, operations: WritableKeyPathOperations.self)
    public enum Signature<Root, Next, Value> {
        case leaf(step: WritableKeyPath<Root, Value>, hopID: PathHopID)
        case branch(step: WritableKeyPath<Root, Next>, hopID: PathHopID, tail: Inductive<Next, Value>)
    }
}

// MARK: - DependentWritableHop factory overloads

public extension InductiveWritableKeyPath {
    /// Constructs a `Leaf` from a `DependentWritableHop` metatype, extracting `step` from
    /// `H.value` and `hopID` from the non-requirement extension member. Zero runtime overhead —
    /// Swift specializes the generic at compile time, resolving `H.value` and `H.hopID` as
    /// direct static property accesses.
    static func leaf<H: DependentWritableHop>(_: H.Type) -> InductiveWritableKeyPath.Leaf<H.Root, H.Value> {
        Leaf(step: H.value, hopID: H.hopID)
    }

    /// Constructs a `Branch` from a `DependentWritableHop` metatype and a pre-built tail,
    /// extracting `step` from `H.value` and `hopID` from the non-requirement extension member.
    static func branch<H: DependentWritableHop, Tail: InductiveWritableKeyPath.Induction>(
        _: H.Type,
        tail: Tail
    ) -> InductiveWritableKeyPath.Branch<H.Root, H.Value, Tail>
        where Tail.Root == H.Value
    {
        Branch(step: H.value, hopID: H.hopID, tail: tail)
    }
}
