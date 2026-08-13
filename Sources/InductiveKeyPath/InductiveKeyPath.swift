import TypeFamilies

// MARK: - InductiveKeyPath namespace

/// Caseless namespace enum for the GADT key-path family.
///
/// `@GADT` generates the family scaffolding as peers into this namespace: the `Induction` family
/// bound, the `Match` discriminator, the `Visitor` protocol, and the `Leaf`/`Branch` case structs.
/// Construct paths with `InductiveKeyPath.Leaf`/`InductiveKeyPath.Branch` (or the `#inductive` /
/// `#keypath` macros) — typed, existential-free, stack-allocated.
public enum InductiveKeyPath {
    /// The ADT spec — a bare case list. `leaf` is a single property access from `Root` to `Value`;
    /// `branch` is a first access from `Root` to an intermediate `Next`, followed by the recursive
    /// tail (marked ``TypeFamilies/Inductive``, which `@GADT` lifts to a constrained generic tail
    /// `Branch<Root, Next, Tail>` with `Value == Tail.Value`). `operations:` names
    /// ``KeyPathOperations`` — the protocol the generated `Induction` refines — so the composed
    /// `keyPath`, cut-eliminated `componentKeyPaths`, `match`, and the borrowed witness are family-wide.
    @GADT(namespace: InductiveKeyPath.self, operations: KeyPathOperations.self)
    public enum Signature<Root, Next, Value> {
        case leaf(step: KeyPath<Root, Value>, hopID: PathHopID)
        case branch(step: KeyPath<Root, Next>, hopID: PathHopID, tail: Inductive<Next, Value>)
    }
}

// MARK: - DependentHop factory overloads

public extension InductiveKeyPath {
    /// Constructs a `Leaf` from a `DependentHop` metatype, extracting `step` from `H.value` and
    /// `hopID` from the non-requirement extension member. Zero runtime overhead — Swift
    /// specializes the generic at compile time, resolving `H.value` and `H.hopID` as direct
    /// static property accesses.
    static func leaf<H: DependentHop>(_: H.Type) -> InductiveKeyPath.Leaf<H.Root, H.Value> {
        Leaf(step: H.value, hopID: H.hopID)
    }

    /// Constructs a `Branch` from a `DependentHop` metatype and a pre-built tail, extracting
    /// `step` from `H.value` and `hopID` from the non-requirement extension member.
    static func branch<H: DependentHop, Tail: InductiveKeyPath.Induction>(
        _: H.Type,
        tail: Tail
    ) -> InductiveKeyPath.Branch<H.Root, H.Value, Tail>
        where Tail.Root == H.Value
    {
        Branch(step: H.value, hopID: H.hopID, tail: tail)
    }
}
