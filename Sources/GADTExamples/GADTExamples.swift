import Foundation
import InductiveKeyPath
import TypeFamilies

// MARK: - @GADT redesign in progress (Plan 2.13)

//
// The Plan 2.10 `@GADT` — which generated cosmetic PascalCase peer structs that only *declared*
// conformance, forced recursive slots to `any P`, and emitted a deprecation extension — has been
// retired. As of Plan 2.13 the macro generates the full induction scaffolding (the `Induction`
// protocol, `Match`, `Visitor`, per-case structs with `Inductive` slots lifted to constrained
// generic tails, and `match`/`fold`/`accept` wiring) from a readable ADT `Signature` enum written
// against a required `@GADT(namespace:)` argument.
//
// Phase 2 validates that generation *type-checks* against a self-contained single-recursive shape
// and the multi-recursive `Tree` shape below (a compile-only fixture — the fully worked examples,
// dogfooded onto `InductiveKeyPath`/`InductiveCasePath`, land in Phase 3).
//

// MARK: - Multi-recursive Tree fixture (compile-only, Phase 2)

/// Domain protocol the generated `Tree.Induction` refines. Declaring `leafCount` as a requirement
/// lets a recursive `Node` compose it through its generic tails (`left.leafCount`), since each tail
/// is a `Tree.Induction` and `Induction` refines this protocol.
public protocol TreeReducible {
    /// Number of leaves reachable from this node.
    var leafCount: Int { get }
}

/// Caseless namespace enum holding the generated `Tree` induction scaffolding.
public enum Tree {
    /// The ADT spec: a leaf value or an internal node with two independent recursive subtrees.
    /// `@GADT` lifts each `Inductive<Value>` slot to a constrained generic tail (`Left`, `Right`).
    @GADT(namespace: Tree.self)
    public enum Signature<Value>: TreeReducible {
        case leaf(Value)
        case node(left: Inductive<Value>, right: Inductive<Value>)
    }
}

/// The spec enum's own domain conformance is a compile-time formality: the macro requires it to name
/// the domain protocol, but the spec value is never used as a domain witness (the generated structs
/// are). The real semantics live on `Tree.Leaf`/`Tree.Node` below.
public extension Tree.Signature {
    var leafCount: Int {
        0
    }
}

/// Number of leaves reachable from a `Tree` node — the domain semantics, supplied on the generated
/// structs. `@GADT` generates the structs and their `match`/`fold`/`accept`; the user writes only
/// these extensions.
public extension Tree.Leaf {
    var leafCount: Int {
        1
    }
}

public extension Tree.Node {
    var leafCount: Int {
        left.leafCount + right.leafCount
    }
}

// MARK: - Single-recursive fixture (compile-only, Phase 2)

/// Domain protocol for a single-recursive chain, refined by `Chain.Induction`. Declaring `depth`
/// as a requirement lets a recursive `Branch` compose it through its generic tail (`tail.depth`).
///
/// The chain shape mirrors the key-path GADT that Phase 3 dogfoods onto `InductiveKeyPath`: a leaf
/// fixing the `Root`/`Value` endpoints, and a branch carrying an intermediate index `Next` before
/// its `Inductive<Next, Value>` tail. `depth` stands in for the domain operation so the fixture is
/// self-contained (no key-path composition, which is Phase 3's dogfooding concern).
public protocol ChainReducible<Root, Value> {
    associatedtype Root
    associatedtype Value
    /// Number of branch hops from this node to the base case.
    var depth: Int { get }
}

/// Caseless namespace enum holding the generated single-recursive scaffolding.
public enum Chain {
    /// A leaf fixing the `Root`/`Value` endpoints, or a branch carrying an intermediate index
    /// `Next` before the recursive tail. `@GADT` lifts the `Inductive<Next, Value>` slot to a
    /// constrained generic tail (`Branch<Root, Next, Tail> where Tail.Root == Next`,
    /// `Value = Tail.Value`).
    @GADT(namespace: Chain.self)
    public enum Signature<Root, Next, Value>: ChainReducible {
        case leaf(root: Root, value: Value)
        case branch(head: Root, tail: Inductive<Next, Value>)
    }
}

/// The spec enum's own domain conformance is a compile-time formality (see the `Tree` note); the
/// real semantics live on the generated `Chain.Leaf`/`Chain.Branch` structs below.
public extension Chain.Signature {
    var depth: Int {
        0
    }
}

public extension Chain.Leaf {
    var depth: Int {
        0
    }
}

public extension Chain.Branch {
    var depth: Int {
        1 + tail.depth
    }
}

/// Runs the Phase 2 compile-only `@GADT` fixtures, exercising the generated `match`/`fold`/`accept`
/// wiring and the user-supplied domain operations.
///
/// The fully worked, dogfooded examples land in Phase 3; this Phase 2 driver proves the generated
/// scaffolding type-checks and runs for both the single-recursive and multi-recursive shapes.
public func runGADTExamples() {
    print("=== @GADT — Live Macro Examples (Phase 2 fixtures) ===")
    print()

    // Multi-recursive Tree: node(leaf, node(leaf, leaf)) → 3 leaves.
    let tree = Tree.Node(
        left: Tree.Leaf(value: 1),
        right: Tree.Node(left: Tree.Leaf(value: 2), right: Tree.Leaf(value: 3))
    )
    print("Tree leafCount: \(tree.leafCount)")
    print("Tree root match: \(tree.match)")

    // Single-recursive Chain: branch -> branch -> leaf, depth 2. The intermediate index `Next` is
    // lifted per branch; `Value` flows from the leaf through each tail.
    let chain = Chain.Branch(
        head: "root",
        tail: Chain.Branch(head: 0, tail: Chain.Leaf(root: 1.5, value: true))
    )
    print("Chain depth: \(chain.depth)")
    print("Chain root match: \(chain.match)")
    print()
}
