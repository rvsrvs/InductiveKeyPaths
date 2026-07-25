import InductiveKeyPath
import TypeFamilies

// MARK: - @GADT — Worked Example: a type-safe labelled binary tree

//
// A hand-written, worked demonstration of what `@GADT` buys you on a familiar recursive ADT: a
// binary tree that carries a `Value` at every node — a `tip` holding one value, or an internal
// `node` holding a value and two subtrees. Where the `Tree`/`Chain` fixtures in `GADTExamples.swift`
// are terse compile-only checks, this file is narrated end to end so you can see every generated
// affordance in one place and how each is meant to be used.
//
// From the bare `Signature` case list below, `@GADT` generates, into the `LabelledTree` namespace:
//   • `LabelledTree.Induction`  — the family bound every node conforms to (refines the `operations:`
//                                 protocol `TreeWalking` and `InductiveElement`)
//   • `LabelledTree.Match`      — a `Sendable` discriminator enum (`.tip` / `.node`)
//   • `LabelledTree.Visitor`    — an open double-dispatch protocol (`visitTip` / `visitNode`)
//   • one struct per case       — `Tip<Value>` and `Node<Value, Left, Right>`, each with a public
//                                 memberwise `init` and its `match`/`fold`/`accept` wired
//
// Each recursive slot (`Inductive<Value>`) is lifted to a *constrained generic tail* — `Node<Value,
// Left, Right>` where `Left`/`Right` are themselves `LabelledTree.Induction` with `.Value == Value`.
// That is the whole point: a subtree is not an erased `any LabelledTree`, it is a statically-typed
// subtree, so recursion stays on the typed rails and the compiler checks the label type end to end.
//

// MARK: - Operations protocol (the eliminator surface)

/// The domain operations every tree node supports. `@GADT(operations:)` makes the generated
/// `LabelledTree.Induction` refine this protocol, so every case struct — and every typed subtree
/// reached through a generic slot — offers `size`/`height`/`inOrder`. Recursion is expressed here,
/// once per case, by composing the same operation over the node's typed children (`left.size`,
/// `right.inOrder`). This is the catamorphism, realised without existentials or downcasts.
public protocol TreeWalking {
    /// The label type carried at every node. Unifies with the generated `Induction.Value`.
    associatedtype Value
    /// Total number of nodes in the subtree.
    var size: Int { get }
    /// Longest root-to-tip path length, in nodes.
    var height: Int { get }
    /// Every label, left-subtree then node then right-subtree (in-order traversal).
    var inOrder: [Value] { get }
}

// MARK: - The ADT spec

/// Caseless namespace enum holding the generated labelled-tree scaffolding.
public enum LabelledTree {
    /// The ADT spec: a bare case list. A `tip` carries a single label; a `node` carries a label and
    /// two recursive subtrees. Each `Inductive<Value>` slot is lifted to a constrained generic tail
    /// whose own `Value` is pinned equal to this node's — so the whole tree shares one label type.
    @GADT(namespace: LabelledTree.self, operations: TreeWalking.self)
    public enum Signature<Value> {
        case tip(Value)
        case node(value: Value, left: Inductive<Value>, right: Inductive<Value>)
    }
}

// MARK: - Domain semantics on the generated structs

// `@GADT` generates the structs and their `match`/`fold`/`accept`; you write only these extensions.
// Each recurses through the node's *typed* children — no downcast, no `any`, no `Mirror`.

public extension LabelledTree.Tip {
    var size: Int {
        1
    }

    var height: Int {
        1
    }

    var inOrder: [Value] {
        [value]
    }
}

public extension LabelledTree.Node {
    var size: Int {
        left.size + 1 + right.size
    }

    var height: Int {
        1 + max(left.height, right.height)
    }

    var inOrder: [Value] {
        left.inOrder + [value] + right.inOrder
    }
}

// MARK: - Driver

/// Builds a small labelled tree and exercises the three generated dispatch mechanisms: the
/// `operations:`-protocol catamorphism (`size`/`height`/`inOrder`), the one-level `fold`, and the
/// `Match` discriminator.
public func runLabelledTreeExample() {
    print("=== @GADT — Worked Example: labelled binary tree ===")
    print()

    // Build the tree
    //          4
    //         / \
    //        2   5
    //       / \
    //      1   3
    // whose static type spells out the whole shape as nested generic tails.
    let tree = LabelledTree.Node(
        value: 4,
        left: LabelledTree.Node(
            value: 2,
            left: LabelledTree.Tip(value: 1),
            right: LabelledTree.Tip(value: 3)
        ),
        right: LabelledTree.Tip(value: 5)
    )

    // 1. Catamorphism via the operations protocol — recursion on the typed rails.
    print("size:     \(tree.size)")
    print("height:   \(tree.height)")
    print("inOrder:  \(tree.inOrder)")

    // 2. One-level `fold`: dispatch on the root constructor without walking the children. The
    //    recursive `node` handler receives the node itself (`Self`); here we only read its label.
    let rootDescription = tree.fold(
        tip: { "a single tip holding \($0.value)" },
        node: { "an internal node labelled \($0.value)" }
    )
    print("root is:  \(rootDescription)")

    // 3. `Match` discriminator — a plain Sendable enum for a quick structural tag.
    print("root tag: \(tree.match)")
    print()
}
