import KeyPathAlgebra
import Testing
import TypeFamilies
@testable import InductiveKeyPath
@testable import TestFixtures

// MARK: - keyPath property tests

@Suite("InductiveKeyPath.keyPath")
struct InductiveKeyPathKeyPathTests {
    // MARK: Leaf

    @Test
    func leaf_returnsStoredKeyPath() {
        let ikp = InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        #expect(ikp.keyPath == \Base1.i)
    }

    @Test
    func leaf_string_returnsStoredKeyPath() {
        let ikp = InductiveKeyPath.Leaf(step: \Base1.s, hopID: PathHopID(Base1.SHop.self))
        #expect(ikp.keyPath == \Base1.s)
    }

    // MARK: Two components

    @Test
    func twoComponents_matchesAppendedKeyPath() {
        let ikp = InductiveKeyPath.Branch(
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        )
        let expected = (\Parent1.base1).appending(path: \Base1.i)
        #expect(ikp.keyPath == expected)
    }

    @Test
    func twoComponents_readsCorrectValue() {
        let parent = Parent1(base1: Base1(i: 42, s: "hello"), base2: Base2(), i: 0)
        let ikp = InductiveKeyPath.Branch(
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        )
        #expect(parent[keyPath: ikp.keyPath] == 42)
    }

    // MARK: Three components

    @Test
    func threeComponents_matchesAppendedKeyPath() {
        let ikp = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
                tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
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
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
                tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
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
            step: \GreatGrandParent.grandParent, hopID: PathHopID(GreatGrandParent.GrandParentHop.self),
            tail: InductiveKeyPath.Branch(
                step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
                tail: InductiveKeyPath.Branch(
                    step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
                    tail: InductiveKeyPath.Leaf(step: \Base1.s, hopID: PathHopID(Base1.SHop.self))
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
            step: \Ancestor.greatGrandParent, hopID: PathHopID(Ancestor.GreatGrandParentHop.self),
            tail: InductiveKeyPath.Branch(
                step: \GreatGrandParent.grandParent, hopID: PathHopID(GreatGrandParent.GrandParentHop.self),
                tail: InductiveKeyPath.Branch(
                    step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
                    tail: InductiveKeyPath.Branch(
                        step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
                        tail: InductiveKeyPath.Leaf(step: \Base1.s, hopID: PathHopID(Base1.SHop.self))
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
            step: \PrimalAncestor.ancestor, hopID: PathHopID(PrimalAncestor.AncestorHop.self),
            tail: InductiveKeyPath.Branch(
                step: \Ancestor.greatGrandParent, hopID: PathHopID(Ancestor.GreatGrandParentHop.self),
                tail: InductiveKeyPath.Branch(
                    step: \GreatGrandParent.grandParent, hopID: PathHopID(GreatGrandParent.GrandParentHop.self),
                    tail: InductiveKeyPath.Branch(
                        step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
                        tail: InductiveKeyPath.Branch(
                            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
                            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
                        )
                    )
                )
            )
        )
        #expect(root[keyPath: ikp.keyPath] == 123)
    }

    // MARK: Direct-construction keyPath chains

    //
    // Phase 3 note: `#inductive` macro generates bare `XxxHop` names that only resolve when the
    // hop enum is in unqualified scope. TestFixtures hop tokens live as qualified members
    // (e.g. `Base1.IHop`, `Parent1.Base1Hop`), not as bare names. These tests use direct
    // GADT construction; macro expansion correctness is tested in MacroExpansionTests.swift.

    @Test
    func directLeaf_keyPathEqualsPlainKeyPath() {
        let ikp = InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        #expect(ikp.keyPath == \Base1.i)
    }

    @Test
    func directTwoComponents_readsCorrectValue() {
        let parent = Parent1(base1: Base1(i: 55, s: "hi"), base2: Base2(), i: 0)
        let ikp = InductiveKeyPath.Branch(
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        )
        #expect(parent[keyPath: ikp.keyPath] == 55)
    }

    @Test
    func directThreeComponents_readsCorrectValue() {
        let gp = GrandParent(
            base3: Base3(),
            parent1: Parent1(base1: Base1(i: 77, s: "q"), base2: Base2(), i: 0),
            i: 0
        )
        let ikp = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
                tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
            )
        )
        #expect(gp[keyPath: ikp.keyPath] == 77)
    }

    @Test
    func directSixComponents_readsCorrectValue() {
        let root = PrimalAncestor(ancestor: Ancestor(greatGrandParent: GreatGrandParent(
            grandParent: GrandParent(
                base3: Base3(),
                parent1: Parent1(base1: Base1(i: 9, s: "nine"), base2: Base2(), i: 0),
                i: 0
            )
        )))
        let ikp = InductiveKeyPath.Branch(
            step: \PrimalAncestor.ancestor, hopID: PathHopID(PrimalAncestor.AncestorHop.self),
            tail: InductiveKeyPath.Branch(
                step: \Ancestor.greatGrandParent, hopID: PathHopID(Ancestor.GreatGrandParentHop.self),
                tail: InductiveKeyPath.Branch(
                    step: \GreatGrandParent.grandParent, hopID: PathHopID(GreatGrandParent.GrandParentHop.self),
                    tail: InductiveKeyPath.Branch(
                        step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
                        tail: InductiveKeyPath.Branch(
                            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
                            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
                        )
                    )
                )
            )
        )
        #expect(root[keyPath: ikp.keyPath] == 9)
    }

    // MARK: Type erasure

    @Test
    func keyPath_erasesNextType() {
        let twoHop = InductiveKeyPath.Branch(
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        )
        let erased: KeyPath<Parent1, Int> = twoHop.keyPath
        let parent = Parent1(base1: Base1(i: 11, s: ""), base2: Base2(), i: 0)
        #expect(parent[keyPath: erased] == 11)
    }
}
