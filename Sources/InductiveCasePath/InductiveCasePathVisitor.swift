// MARK: - InductiveCasePathVisitor

/// The visitor protocol of the inductive case-path family — the generated
/// `InductiveCasePath.Visitor`.
///
/// `@GADT` generates `InductiveCasePath.Visitor` with `visitLeaf`/`visitBranch` requirements and
/// wires the static-dispatch `accept` on each case struct. This typealias preserves the historical
/// `InductiveCasePathVisitor` spelling.
///
/// Implement `visitLeaf` and `visitBranch` to eliminate a value of any `InductiveCasePathElement`
/// without heap allocation. The compiler monomorphizes `visitBranch` per `(V, Next, Tail)` triple,
/// giving static dispatch with no existential overhead.
public typealias InductiveCasePathVisitor = InductiveCasePath.Visitor
