import InductiveKeyPath
import TypeFamilies

// MARK: - @GADT(witness: .borrowed) — compile-only fixture (Plan 2.14 Phase 2)

//
// Proves the `.borrowed` mode's real macro expansion type-checks end-to-end: the generated
// `Induction` refines `BorrowedWitnessProviding` (so `withBorrowedWitness` is delivered by the base
// default), each generated case struct supplies the `_makeBorrowedWitness(_:)` primitive, and the
// reused `InductionVTable`/`BorrowedInduction` witness peers compile with the lifted generic tails —
// for both the linear (`Leaf`/`Branch`) and the multi-recursive (`Node`) shapes.
//
// This replaces the Phase 1 hand-transcribed `BorrowedWitnessSpike.swift`: the wiring it stood in by
// hand is now emitted by `@GADT(witness: .borrowed)` itself. The full five-call-site dogfooding of
// the shipping families lands in Phase 3; here `match` is the only witnessed requirement (the domain
// key-path semantics are added by extensions in Phase 3).
//

/// Domain marker the generated `BorrowedChain.Induction` refines (mirrors `KeyPathAccessing`).
///
/// `~Copyable & ~Escapable` (Plan 3.1 D2): the generated `.borrowed` `Induction` is `~Copyable`, and a
/// `~Copyable` protocol may only refine a domain marker that is itself `~Copyable`, so the marker is
/// widened. Suppressing `Copyable`/`Escapable` here *permits* the non-copyable generated conformers
/// without forbidding a `Copyable & Escapable` conformer.
public protocol BorrowedChainAccessing: ~Copyable & ~Escapable {}

/// Caseless namespace holding the `.borrowed` single-recursive scaffolding.
public enum BorrowedChain {
    /// A leaf fixing `Root`/`Value`, or a branch carrying an intermediate `Next` before the tail.
    @GADT(namespace: BorrowedChain.self, witness: .borrowed)
    public enum Signature<Root, Next, Value>: BorrowedChainAccessing {
        case leaf(root: Root, value: Value)
        case branch(head: Root, tail: Inductive<Next, Value>)
    }
}

/// Domain marker the generated `BorrowedTree.Induction` refines.
///
/// `~Copyable & ~Escapable` for the same reason as ``BorrowedChainAccessing`` (Plan 3.1 D2): the
/// generated `.borrowed` `Induction` is `~Copyable` and can only refine a `~Copyable` marker.
public protocol BorrowedTreeAccessing: ~Copyable & ~Escapable {}

/// Caseless namespace holding the `.borrowed` multi-recursive scaffolding.
public enum BorrowedTree {
    /// A leaf value, or an internal node with two independent recursive subtrees.
    @GADT(namespace: BorrowedTree.self, witness: .borrowed)
    public enum Signature<Value>: BorrowedTreeAccessing {
        case leaf(Value)
        case node(left: Inductive<Value>, right: Inductive<Value>)
    }
}

/// Exercises the base-default `withBorrowedWitness` entry point on both `.borrowed` families,
/// reading the witnessed `match` requirement through the borrowed witness.
///
/// The generated case structs are now `~Copyable` (Plan 3.1 D2), so the chain/tree are built and then
/// *borrowed* — never copied — by `withBorrowedWitness` (a `borrowing` method): a long inductive chain
/// is passed by borrow, not by wholesale copy, which is the reason the `.borrowed` mode exists.
public func runBorrowedGADTExample() {
    let chain = BorrowedChain.Branch(
        head: "root",
        tail: BorrowedChain.Leaf(root: 0, value: true)
    )
    chain.withBorrowedWitness { witness in
        print("BorrowedChain branch match: \(witness.match)")
    }

    let tree = BorrowedTree.Node(
        left: BorrowedTree.Leaf(value: 1),
        right: BorrowedTree.Leaf(value: 2)
    )
    tree.withBorrowedWitness { witness in
        print("BorrowedTree node match: \(witness.match)")
    }
}
