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
    /// `components`, `match`, `preview`/`review`, `isEqual`, and the borrowed witness are
    /// family-wide.
    ///
    /// `prismWitness` in `leaf` and `branch` carries the `AnyPrismWitness` that routes
    /// `preview`/`review` through `@Prism`-generated `guard case` methods — zero heap per call.
    /// Paths constructed without an explicit `prismWitness` use the backward-compatible
    /// `init(casePath:hopID:)` / `init(casePath:hopID:tail:)` convenience initialisers which
    /// fall back to the `Case<Value>` path.
    @GADT(namespace: InductiveCasePath.self, operations: CasePathOperations.self)
    public enum Signature<Root, Next, Value> {
        case leaf(casePath: CasePath<Root, Value>, hopID: PathHopID, prismWitness: AnyPrismWitness<Root, Value>)
        case branch(
            casePath: CasePath<Root, Next>,
            hopID: PathHopID,
            prismWitness: AnyPrismWitness<Root, Next>,
            tail: Inductive<Next, Value>
        )
    }
}
