import KeyPathAlgebra
import Testing
@testable import InductiveKeyPath
@testable import TestFixtures

// MARK: - keyPath property tests

@Suite("InductiveKeyPath.keyPath")
struct InductiveKeyPathKeyPathTests {
    // MARK: Leaf

    @Test
    func leaf_returnsStoredKeyPath() {
        let ikp = InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        #expect(ikp.keyPath == \Base1.i)
    }

    @Test
    func leaf_string_returnsStoredKeyPath() {
        let ikp = InductiveKeyPath.Leaf(step: \Base1.s, name: "s")
        #expect(ikp.keyPath == \Base1.s)
    }

    // MARK: Two components

    @Test
    func twoComponents_matchesAppendedKeyPath() {
        let ikp = InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        )
        let expected = (\Parent1.base1).appending(path: \Base1.i)
        #expect(ikp.keyPath == expected)
    }

    @Test
    func twoComponents_readsCorrectValue() {
        let parent = Parent1(base1: Base1(i: 42, s: "hello"), base2: Base2(), i: 0)
        let ikp = InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        )
        #expect(parent[keyPath: ikp.keyPath] == 42)
    }

    // MARK: Three components

    @Test
    func threeComponents_matchesAppendedKeyPath() {
        let ikp = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, name: "parent1",
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, name: "base1",
                tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
            )
        )
        let expected = (\GrandParent.parent1)
            .appending(path: \Parent1.base1)
            .appending(path: \Base1.i)
        #expect(ikp.keyPath == expected)
    }

    @Test
    func threeComponents_readsCorrectValue() {
        let gp = GrandParent(
            base3: Base3(),
            parent1: Parent1(base1: Base1(i: 99, s: "x"), base2: Base2(), i: 0),
            i: 0
        )
        let ikp = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, name: "parent1",
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, name: "base1",
                tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
            )
        )
        #expect(gp[keyPath: ikp.keyPath] == 99)
    }

    // MARK: Four components

    @Test
    func fourComponents_readsCorrectValue() {
        let ggp = GreatGrandParent(grandParent: GrandParent(
            base3: Base3(),
            parent1: Parent1(base1: Base1(i: 7, s: "seven"), base2: Base2(), i: 0),
            i: 0
        ))
        let ikp = InductiveKeyPath.Branch(
            step: \GreatGrandParent.grandParent, name: "grandParent",
            tail: InductiveKeyPath.Branch(
                step: \GrandParent.parent1, name: "parent1",
                tail: InductiveKeyPath.Branch(
                    step: \Parent1.base1, name: "base1",
                    tail: InductiveKeyPath.Leaf(step: \Base1.s, name: "s")
                )
            )
        )
        #expect(ggp[keyPath: ikp.keyPath] == "seven")
    }

    // MARK: Five components

    @Test
    func fiveComponents_readsCorrectValue() {
        let ancestor = Ancestor(greatGrandParent: GreatGrandParent(grandParent: GrandParent(
            base3: Base3(),
            parent1: Parent1(base1: Base1(i: 0, s: "deep"), base2: Base2(), i: 0),
            i: 0
        )))
        let ikp = InductiveKeyPath.Branch(
            step: \Ancestor.greatGrandParent, name: "greatGrandParent",
            tail: InductiveKeyPath.Branch(
                step: \GreatGrandParent.grandParent, name: "grandParent",
                tail: InductiveKeyPath.Branch(
                    step: \GrandParent.parent1, name: "parent1",
                    tail: InductiveKeyPath.Branch(
                        step: \Parent1.base1, name: "base1",
                        tail: InductiveKeyPath.Leaf(step: \Base1.s, name: "s")
                    )
                )
            )
        )
        #expect(ancestor[keyPath: ikp.keyPath] == "deep")
    }

    // MARK: Six components (tail-recursive)

    @Test
    func sixComponents_readsCorrectValue() {
        let root = PrimalAncestor(ancestor: Ancestor(greatGrandParent: GreatGrandParent(
            grandParent: GrandParent(
                base3: Base3(),
                parent1: Parent1(base1: Base1(i: 123, s: "z"), base2: Base2(), i: 0),
                i: 0
            )
        )))
        let ikp = InductiveKeyPath.Branch(
            step: \PrimalAncestor.ancestor, name: "ancestor",
            tail: InductiveKeyPath.Branch(
                step: \Ancestor.greatGrandParent, name: "greatGrandParent",
                tail: InductiveKeyPath.Branch(
                    step: \GreatGrandParent.grandParent, name: "grandParent",
                    tail: InductiveKeyPath.Branch(
                        step: \GrandParent.parent1, name: "parent1",
                        tail: InductiveKeyPath.Branch(
                            step: \Parent1.base1, name: "base1",
                            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
                        )
                    )
                )
            )
        )
        #expect(root[keyPath: ikp.keyPath] == 123)
    }

    // MARK: Macro-produced chains

    @Test
    func macroLeaf_keyPathEqualsPlainKeyPath() {
        let ikp = #inductive(\Base1.i)
        #expect(ikp.keyPath == \Base1.i)
    }

    @Test
    func macroTwoComponents_readsCorrectValue() {
        let parent = Parent1(base1: Base1(i: 55, s: "hi"), base2: Base2(), i: 0)
        let ikp = #inductive(\Parent1.base1.i)
        #expect(parent[keyPath: ikp.keyPath] == 55)
    }

    @Test
    func macroThreeComponents_readsCorrectValue() {
        let gp = GrandParent(
            base3: Base3(),
            parent1: Parent1(base1: Base1(i: 77, s: "q"), base2: Base2(), i: 0),
            i: 0
        )
        let ikp = #inductive(\GrandParent.parent1.base1.i)
        #expect(gp[keyPath: ikp.keyPath] == 77)
    }

    @Test
    func macroSixComponents_readsCorrectValue() {
        let root = PrimalAncestor(ancestor: Ancestor(greatGrandParent: GreatGrandParent(
            grandParent: GrandParent(
                base3: Base3(),
                parent1: Parent1(base1: Base1(i: 9, s: "nine"), base2: Base2(), i: 0),
                i: 0
            )
        )))
        let ikp = #inductive(
            \PrimalAncestor.ancestor.greatGrandParent.grandParent.parent1.base1.i
        )
        #expect(root[keyPath: ikp.keyPath] == 9)
    }

    // MARK: Type erasure

    @Test
    func keyPath_erasesNextType() {
        let twoHop = InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        )
        let erased: KeyPath<Parent1, Int> = twoHop.keyPath
        let parent = Parent1(base1: Base1(i: 11, s: ""), base2: Base2(), i: 0)
        #expect(parent[keyPath: erased] == 11)
    }
}
