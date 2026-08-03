import InductiveKeyPath
import TypeFamilies

// MARK: - @GADT(witness: .copyable) — CopyableInduction fixture (Plan 2026-08-02 Phase 3)

//
// Proves the `.copyable` mode end-to-end: a `CopyableChain` family is defined with
// `@GADT(namespace: CopyableChain.self, witness: .copyable)`, a `CopyableInduction` snapshot struct
// is generated (containing only `var match: Match`), and the witness is stored as a plain `let`
// across a call boundary — the motivating use case for the `.copyable` mode.
//
// `CopyableInduction` only stores `var match: Match`; operations properties (e.g. `depth`) are NOT
// available on the witness because the macro cannot perform type-lookup at expansion time.
//
// Shape notes:
//   - `case leaf(step: Int)` — `Leaf` has no generic type parameters (all payload types are concrete).
//   - `case branch(head: Int, tail: Inductive<Root, Value>)` — `Branch<Root, Value, Tail: Induction>`
//     is generic; the tail must be an existing `CopyableChain.Induction` conformer (e.g. `Leaf`).
//

/// Minimal operations protocol for `CopyableChain`.
///
/// `CopyableInduction` stores only `var match: Match` regardless of what operations are declared,
/// because the macro cannot perform type-lookup at expansion time (Plan 2026-08-02 D1). Providing
/// `operations:` here demonstrates the standard usage pattern — the generated `Induction` refines
/// `CopyableChainFoldable`, even though the snapshot struct cannot mirror its requirements.
///
/// See coding-standards → swift/01-SwiftConventions.md §GADT for the full operations-protocol pattern.
public protocol CopyableChainFoldable {}

/// Caseless namespace holding the `.copyable` single-recursive scaffolding.
public enum CopyableChain {
    /// A leaf with a concrete `step: Int` payload, or a branch carrying a head and a recursive tail.
    /// `@GADT(witness: .copyable)` generates a `CopyableInduction` snapshot struct
    /// and inlines `var copyableWitness: CopyableChain.CopyableInduction` into each case struct.
    @GADT(namespace: CopyableChain.self, operations: CopyableChainFoldable.self, witness: .copyable)
    public enum Signature<Root, Value> {
        case leaf(step: Int)
        case branch(head: Int, tail: Inductive<Root, Value>)
    }
}

/// Accepts a `CopyableInduction` witness across a call boundary and prints its `match` tag.
///
/// `CopyableInduction` is `Copyable` and `Sendable` — it can be freely stored and passed, unlike the
/// `~Copyable` / `~Escapable` witnesses produced by `.borrowed` mode. Only `var match: Match` is
/// available on the witness.
private func describeWitness(_ witness: CopyableChain.CopyableInduction) {
    switch witness.match {
        case .leaf:
            print("CopyableWitness: leaf")
        case .branch:
            print("CopyableWitness: branch")
    }
}

/// Demonstrates the `.copyable` witness mode: builds a `Leaf` and a `Branch`, captures each
/// `copyableWitness` as a plain `let`, and passes it across a call boundary.
public func runCopyableWitnessExample() {
    // Leaf case — `Leaf` is non-generic (step: Int carries no type parameters).
    let leaf = CopyableChain.Leaf(step: 42)
    let leafWitness: CopyableChain.CopyableInduction = leaf.copyableWitness
    print("CopyableChain leaf step: \(leaf.step)")
    describeWitness(leafWitness)

    // Branch case — `Branch<Root, Value, Tail: Induction>`; tail is the inner `Leaf`.
    // `Root` and `Value` cannot be inferred from the non-generic `Leaf` tail, so annotate explicitly.
    let branch: CopyableChain.Branch<Void, Int, CopyableChain.Leaf> = CopyableChain.Branch(
        head: 7, tail: CopyableChain.Leaf(step: 0)
    )
    let branchWitness: CopyableChain.CopyableInduction = branch.copyableWitness
    print("CopyableChain branch head: \(branch.head)")
    describeWitness(branchWitness)
}
