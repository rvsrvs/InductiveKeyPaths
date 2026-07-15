import KeyPathAlgebra
import Testing
@testable import TestFixtures

// MARK: - keyPath property tests

@Suite("InductiveKeyPath.keyPath")
struct InductiveKeyPathKeyPathTests {
    // MARK: Leaf

    @Test
    func leaf_returnsStoredKeyPath() {
        let ikp = InductiveKeyPath<Base1, Never, Int>(keyPath: \Base1.i, name: "i")
        #expect(ikp.keyPath == \Base1.i)
    }

    @Test
    func leaf_string_returnsStoredKeyPath() {
        let ikp = InductiveKeyPath<Base1, Never, String>(keyPath: \Base1.s, name: "s")
        #expect(ikp.keyPath == \Base1.s)
    }

    // MARK: Two components

    @Test
    func twoComponents_matchesAppendedKeyPath() {
        let ikp = InductiveKeyPath(\Parent1.base1, name: "base1", \Base1.i, name: "i")
        let expected = (\Parent1.base1).appending(path: \Base1.i)
        #expect(ikp.keyPath == expected)
    }

    @Test
    func twoComponents_readsCorrectValue() {
        let parent = Parent1(base1: Base1(i: 42, s: "hello"), base2: Base2(), i: 0)
        let ikp = InductiveKeyPath(\Parent1.base1, name: "base1", \Base1.i, name: "i")
        #expect(parent[keyPath: ikp.keyPath] == 42)
    }

    // MARK: Three components

    @Test
    func threeComponents_matchesAppendedKeyPath() {
        let ikp = InductiveKeyPath(
            \GrandParent.parent1, name: "parent1",
            InductiveKeyPath(\Parent1.base1, name: "base1", \Base1.i, name: "i")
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
        let ikp = InductiveKeyPath(
            \GrandParent.parent1, name: "parent1",
            InductiveKeyPath(\Parent1.base1, name: "base1", \Base1.i, name: "i")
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
        let ikp = InductiveKeyPath(
            \GreatGrandParent.grandParent, name: "grandParent",
            InductiveKeyPath(
                \GrandParent.parent1, name: "parent1",
                InductiveKeyPath(\Parent1.base1, name: "base1", \Base1.s, name: "s")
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
        let ikp = InductiveKeyPath(
            \Ancestor.greatGrandParent, name: "greatGrandParent",
            InductiveKeyPath(
                \GreatGrandParent.grandParent, name: "grandParent",
                InductiveKeyPath(
                    \GrandParent.parent1, name: "parent1",
                    InductiveKeyPath(\Parent1.base1, name: "base1", \Base1.s, name: "s")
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
        let ikp = InductiveKeyPath(
            \PrimalAncestor.ancestor, name: "ancestor",
            InductiveKeyPath(
                \Ancestor.greatGrandParent, name: "greatGrandParent",
                InductiveKeyPath(
                    \GreatGrandParent.grandParent, name: "grandParent",
                    InductiveKeyPath(
                        \GrandParent.parent1, name: "parent1",
                        InductiveKeyPath(\Parent1.base1, name: "base1", \Base1.i, name: "i")
                    )
                )
            )
        )
        #expect(root[keyPath: ikp.keyPath] == 123)
    }

    // MARK: Macro-produced chains

    @Test
    func macroLeaf_keyPathEqualsPlainKeyPath() {
        let ikp: InductiveKeyPath<Base1, Never, Int> = #inductive(\Base1.i)
        #expect(ikp.keyPath == \Base1.i)
    }

    @Test
    func macroTwoComponents_readsCorrectValue() {
        let parent = Parent1(base1: Base1(i: 55, s: "hi"), base2: Base2(), i: 0)
        let ikp: InductiveKeyPath<Parent1, Base1, Int> = #inductive(\Parent1.base1.i)
        #expect(parent[keyPath: ikp.keyPath] == 55)
    }

    @Test
    func macroThreeComponents_readsCorrectValue() {
        let gp = GrandParent(
            base3: Base3(),
            parent1: Parent1(base1: Base1(i: 77, s: "q"), base2: Base2(), i: 0),
            i: 0
        )
        let ikp: InductiveKeyPath<GrandParent, Parent1, Int> = #inductive(\GrandParent.parent1.base1.i)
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
        let ikp: InductiveKeyPath<PrimalAncestor, Ancestor, Int> = #inductive(
            \PrimalAncestor.ancestor.greatGrandParent.grandParent.parent1.base1.i
        )
        #expect(root[keyPath: ikp.keyPath] == 9)
    }

    // MARK: Type erasure

    @Test
    func keyPath_erasesNextType() {
        let twoHop: InductiveKeyPath<Parent1, Base1, Int> = InductiveKeyPath(
            \Parent1.base1, name: "base1", \Base1.i, name: "i"
        )
        let erased: KeyPath<Parent1, Int> = twoHop.keyPath
        let parent = Parent1(base1: Base1(i: 11, s: ""), base2: Base2(), i: 0)
        #expect(parent[keyPath: erased] == 11)
    }
}
