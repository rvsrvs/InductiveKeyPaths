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
        case leaf(step: WritableKeyPath<Root, Value>, name: StaticString)
        case branch(step: WritableKeyPath<Root, Next>, name: StaticString, tail: Inductive<Next, Value>)
    }
}
