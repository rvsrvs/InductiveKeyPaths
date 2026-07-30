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
        case leaf(step: KeyPath<Root, Value>, name: StaticString)
        case branch(step: KeyPath<Root, Next>, name: StaticString, tail: Inductive<Next, Value>)
    }
}
