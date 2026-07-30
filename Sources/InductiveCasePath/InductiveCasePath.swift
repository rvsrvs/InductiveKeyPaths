import TypeFamilies

// MARK: - InductiveCasePath namespace

/// Caseless namespace enum for the GADT case-path family.
///
/// `@GADT` generates the family scaffolding as peers into this namespace: the `Induction` family
/// bound, the `Match` discriminator, the `Visitor` protocol, and the `Leaf`/`Branch` case structs.
/// Construct paths with `InductiveCasePath.Leaf`/`InductiveCasePath.Branch` (or the `#inductive` /
/// `#casePath` macros) — typed, existential-free, stack-allocated.
public enum InductiveCasePath {
    /// The ADT spec — a bare case list. `leaf` is a single enum-case projection from `Root` to
    /// `Value`; `branch` is a first case-hop from `Root` to an intermediate `Next`, followed by the
    /// recursive tail (marked ``TypeFamilies/Inductive``, which `@GADT` lifts to a constrained
    /// generic tail `Branch<Root, Next, Tail>` with `Value == Tail.Value`). `operations:` names
    /// ``CasePathOperations`` — the protocol the generated `Induction` refines — so
    /// `componentKeyPaths`, `match`, `preview`/`review`, `isEqual`, and the borrowed witness are
    /// family-wide.
    @GADT(namespace: InductiveCasePath.self, operations: CasePathOperations.self)
    public enum Signature<Root, Next, Value> {
        case leaf(casePath: CasePath<Root, Value>, name: StaticString)
        case branch(casePath: CasePath<Root, Next>, name: StaticString, tail: Inductive<Next, Value>)
    }
}
