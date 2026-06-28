import InductiveKeyPath
import Testing

// MARK: - Runtime tests (black-box)

struct InductiveMacroRuntimeTests {

    @Test func leaf_equalsManualLeaf() {
        let ikp: InductiveKeyPath<Base1, Never, Int> = #inductive(\Base1.i)
        let expected = InductiveKeyPath<Base1, Never, Int>(keyPath: \Base1.i)
        #expect(expected.isEqual(to: ikp))
    }

    @Test func twoComponents_equalsManual() {
        let ikp: InductiveKeyPath<Parent1, Base1, Int> = #inductive(\Parent1.base1.i)
        let expected = InductiveKeyPath(\Parent1.base1, \Base1.i)
        #expect(expected.isEqual(to: ikp))
    }

    @Test func threeComponents_equalsManual() {
        let ikp: InductiveKeyPath<GrandParent, Parent1, Int> = #inductive(\GrandParent.parent1.base1.i)
        let expected = InductiveKeyPath(\GrandParent.parent1, InductiveKeyPath(\Parent1.base1, \Base1.i))
        #expect(expected.isEqual(to: ikp))
    }

    @Test func sixComponents_deepChain() {
        let ikp: InductiveKeyPath<PrimalAncestor, Ancestor, Int> = #inductive(\PrimalAncestor.ancestor.greatGrandParent.grandParent.parent1.base1.i)
        let expected = InductiveKeyPath(
            \PrimalAncestor.ancestor,
            InductiveKeyPath(
                \Ancestor.greatGrandParent,
                InductiveKeyPath(
                    \GreatGrandParent.grandParent,
                    InductiveKeyPath(
                        \GrandParent.parent1,
                        InductiveKeyPath(\Parent1.base1, \Base1.i)
                    )
                )
            )
        )
        #expect(expected.isEqual(to: ikp))
    }
}
