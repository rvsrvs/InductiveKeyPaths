import KeyPathAlgebra
import Testing
import TypeFamilies
@testable import InductiveKeyPath
@testable import TestFixtures

// MARK: - Partial order tests — operators (>=~, <=~, >~, <~)

// Companion to PartialOrderTests+Basics.swift.
// Fixture paths used throughout this suite:
//   gp1 = \GrandParent.self            → SelfHop
//   p1  = \GrandParent.parent1         → GrandParent.Parent1Hop
//   b1  = \GrandParent.parent1.base1   → GrandParent.Parent1Hop, Parent1.Base1Hop
//   i   = \GrandParent.parent1.base1.i → GrandParent.Parent1Hop, Parent1.Base1Hop, Base1.IHop
//
// Phase 3: `#inductive` macro calls replaced by direct GADT construction using hop tokens.

@Suite("InductiveKeyPath partial order — operators (>=~, <=~, >~, <~)")
struct InductiveKeyPathPartialOrderOperatorTests {
    // MARK: - Path helpers

    private var makeGP1: InductiveKeyPath.Leaf<GrandParent, GrandParent> {
        InductiveKeyPath.Leaf(step: \GrandParent.self, hopID: PathHopID(SelfHop.self))
    }

    private var makeP1: InductiveKeyPath.Leaf<GrandParent, Parent1> {
        InductiveKeyPath.Leaf(step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self))
    }

    private var makeB1: InductiveKeyPath.Branch<GrandParent, Parent1, InductiveKeyPath.Leaf<Parent1, Base1>> {
        InductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self))
        )
    }

    private var makeI: InductiveKeyPath.Branch<
        GrandParent,
        Parent1,
        InductiveKeyPath.Branch<Parent1, Base1, InductiveKeyPath.Leaf<Base1, Int>>
    > {
        InductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
                tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
            )
        )
    }

    // MARK: Operators (>=~, <=~, >~, <~)

    @Test
    func operators_greaterThanOrEqual_reflexive() {
        let gp1 = makeGP1
        let p1 = makeP1
        let i = makeI
        #expect(gp1 >=~ gp1)
        #expect(p1 >=~ p1)
        #expect(i >=~ i)
    }

    @Test
    func operators_lessThanOrEqual_reflexive() {
        let gp1 = makeGP1
        let i = makeI
        #expect(gp1 <=~ gp1)
        #expect(i <=~ i)
    }

    @Test
    func operators_greaterThanOrEqual_order() {
        // Phase 3: SelfHop is NOT a universal prefix. Use the p1->b1->i chain without gp1.
        let p1 = makeP1
        let b1 = makeB1
        let i = makeI
        #expect(p1 >=~ b1)
        #expect(p1 >=~ i)
        #expect(b1 >=~ i)
        #expect(!(i >=~ p1))
        #expect(!(b1 >=~ p1))
        // gp1 (SelfHop) is unrelated to p1/b1/i chains:
        let gp1 = makeGP1
        #expect(!(gp1 >=~ p1)) // SelfHop != Parent1Hop
        #expect(!(p1 >=~ gp1)) // Parent1Hop != SelfHop
    }

    @Test
    func operators_lessThanOrEqual_order() {
        // Phase 3: SelfHop is NOT a prefix of non-SelfHop paths. Use p1->b1->i chain.
        let p1 = makeP1
        let b1 = makeB1
        let i = makeI
        #expect(i <=~ b1)
        #expect(i <=~ p1)
        #expect(b1 <=~ p1)
        #expect(!(p1 <=~ i))
        #expect(!(p1 <=~ b1))
        // gp1 (SelfHop) is unrelated to p1/b1/i chains:
        let gp1 = makeGP1
        #expect(!(i <=~ gp1)) // SelfHop != Parent1Hop
        #expect(!(gp1 <=~ p1)) // SelfHop != Parent1Hop
    }

    @Test
    func operators_strictGreaterThan() {
        // Phase 3: SelfHop is NOT strictly > non-SelfHop paths. Use p1->b1->i chain.
        let p1 = makeP1
        let b1 = makeB1
        let i = makeI
        #expect(p1 >~ b1)
        #expect(p1 >~ i)
        #expect(b1 >~ i)
        #expect(!(p1 >~ p1)) // not strict
        #expect(!(i >~ p1))
        // gp1 (SelfHop) is not > non-SelfHop:
        let gp1 = makeGP1
        #expect(!(gp1 >~ p1)) // SelfHop != Parent1Hop
        #expect(!(gp1 >~ gp1)) // not strict
    }

    @Test
    func operators_strictLessThan() {
        // Phase 3: i < gp1 is FALSE (SelfHop != Parent1Hop). Use p1->b1->i chain.
        let p1 = makeP1
        let b1 = makeB1
        let i = makeI
        #expect(i <~ b1)
        #expect(i <~ p1)
        #expect(b1 <~ p1)
        #expect(!(i <~ i)) // not strict
        // gp1 (SelfHop) is not related to p1 or i:
        let gp1 = makeGP1
        #expect(!(i <~ gp1)) // SelfHop != Parent1Hop
        #expect(!(gp1 <~ p1)) // SelfHop != Parent1Hop
    }
}
