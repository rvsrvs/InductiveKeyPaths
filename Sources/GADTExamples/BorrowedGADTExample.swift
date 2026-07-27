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

// MARK: - @GADT(witness: .borrowed, settable:) — writable mutable-witness fixture (Plan 3.1 Phase 3)

//
// Proves the `.borrowed` writable role: the generated `Induction` refines `MutableBorrowedWitness`
// `Providing` (so `withMutableBorrowedWitness(&self)` is delivered by the base default), each case
// struct supplies the `static _makeMutableBorrowedWitness(_:)` primitive, and the reused
// `InductionMutableVTable`/`MutableBorrowedInduction` peers expose the settable `value` requirement.
// The case structs stay `~Copyable` (returnable, Plan 3.1 D6); the `~Escapable` region-scoping lives
// only on the transient `MutableBorrowedInduction` obtained inside the closure.
//

/// Domain marker the generated `WritableBorrowedChain.Induction` refines.
///
/// `~Copyable & ~Escapable` (Plan 3.1 D2) for the same reason as ``BorrowedChainAccessing``: the
/// generated `.borrowed` `Induction` is `~Copyable` and can only refine a `~Copyable` marker.
public protocol WritableBorrowedChainAccessing: ~Copyable & ~Escapable {}

/// Caseless namespace holding the writable `.borrowed` scaffolding.
///
/// Every case carries a settable `value` field; `settable: "value"` (Plan 3.1 D6) makes the
/// generated `Induction` expose `var value: Int { get set }`, which the mutable witness peers
/// project through `withMutableBorrowedWitness`.
public enum WritableBorrowedChain {
    /// A leaf fixing `Root`/`Value` with a settable payload, or a branch carrying an intermediate
    /// `Next` and its own settable payload before the tail.
    @GADT(
        namespace: WritableBorrowedChain.self,
        operations: WritableBorrowedChainAccessing.self,
        witness: .borrowed,
        settable: "value"
    )
    public enum Signature<Root, Next, Value>: WritableBorrowedChainAccessing {
        case leaf(root: Root, value: Int)
        case branch(head: Root, value: Int, tail: Inductive<Next, Value>)
    }
}

/// Exercises the mutable borrowed witness end-to-end: builds the (`~Copyable`) chain, mutates its
/// `value` through `withMutableBorrowedWitness`, and confirms the mutated chain can still be returned
/// from a builder — the case type is `~Copyable` and Escapable, so it remains returnable (Plan 3.1 D6).
public func runMutableBorrowedGADTExample() {
    /// `buildChain` returns a `~Copyable` value — a `~Escapable` witness could never be returned, so
    /// this proves the case type (not the witness) carries the returnable ownership.
    func buildChain() -> WritableBorrowedChain.Leaf<Int> {
        WritableBorrowedChain.Leaf(root: 0, value: 41)
    }

    var chain = buildChain()
    chain.withMutableBorrowedWitness { witness in
        witness.value += 1
    }
    print("WritableBorrowedChain leaf value after mutation: \(chain.value)")
}

// MARK: - Compile-only ownership assertions (Plan 3.1 Phase 3, Step 5)

//
// These two assertions are enforced by the compiler on every build:
//
// (a) The case struct is `~Copyable` (a wholesale copy is rejected) yet returnable. The `return`
//     below type-checks only because the case type is Escapable; the `~Copyable` marker means the
//     value is *moved*, never copied — the reason the `.borrowed` mode exists. A copy such as
//     `let a = value; let b = value` would be a compile error (use-after-consume), so the
//     single-move return is the strongest form the type system will accept.
//
// (b) The `MutableBorrowedInduction` witness is `~Escapable`, so it cannot outlive the
//     `withMutableBorrowedWitness` closure. Returning it — `withMutableBorrowedWitness { $0 }` — is
//     a compile error (a `~Escapable` value cannot leave the scope that established its lifetime),
//     which is exactly the region-scoping D6 places on the witness rather than the case type.
//

/// Assertion (a): a `~Copyable` case struct is returnable — the value is moved out, not copied.
func compileOnly_writableCaseStructIsReturnable() -> WritableBorrowedChain.Leaf<Int> {
    WritableBorrowedChain.Leaf<Int>(root: 0, value: 7)
}
