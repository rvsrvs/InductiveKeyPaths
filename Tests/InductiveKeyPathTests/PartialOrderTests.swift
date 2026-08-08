import KeyPathAlgebra
import Testing
import TypeFamilies
@testable import InductiveKeyPath
@testable import TestFixtures

// MARK: - Partial order tests (isSuperpath / isSubpath / >=, <=, >, <)

// Fixture paths used throughout this suite:
//   gp1 = \GrandParent.self            → SelfHop
//   b3  = \GrandParent.base3           → GrandParent.Base3Hop
//   p1  = \GrandParent.parent1         → GrandParent.Parent1Hop
//   b1  = \GrandParent.parent1.base1   → GrandParent.Parent1Hop, Parent1.Base1Hop
//   i   = \GrandParent.parent1.base1.i → GrandParent.Parent1Hop, Parent1.Base1Hop, Base1.IHop
//
// Phase 3: `name: StaticString` replaced by `hopID: PathHopID`. `componentKeyPaths` assertions removed.
// Partial order is now based on `HopSequence.isPrefixOf` rather than string arrays.
// `#inductive` macro calls replaced by direct GADT construction using hop tokens from FixtureHops.swift.

@Suite("InductiveKeyPath partial order (isSuperpath / isSubpath)")
struct InductiveKeyPathPartialOrderTests {
    // MARK: - Path helpers

    private func makeGP1() -> InductiveKeyPath.Leaf<GrandParent, GrandParent> {
        InductiveKeyPath.Leaf(step: \GrandParent.self, hopID: PathHopID(SelfHop.self))
    }

    private func makeB3() -> InductiveKeyPath.Leaf<GrandParent, Base3> {
        InductiveKeyPath.Leaf(step: \GrandParent.base3, hopID: PathHopID(GrandParent.Base3Hop.self))
    }

    private func makeP1() -> InductiveKeyPath.Leaf<GrandParent, Parent1> {
        InductiveKeyPath.Leaf(step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self))
    }

    private func makeB1() -> InductiveKeyPath.Branch<GrandParent, Parent1, InductiveKeyPath.Leaf<Parent1, Base1>> {
        InductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self))
        )
    }

    private func makeI() -> InductiveKeyPath.Branch<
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

    // MARK: Reflexivity: every path is its own superpath and subpath

    @Test
    func reflexivity() {
        let gp1 = makeGP1()
        let b3 = makeB3()
        let p1 = makeP1()
        let b1 = makeB1()
        let i = makeI()
        let r1 = gp1.isSuperpath(of: gp1)
        let r2 = b3.isSuperpath(of: b3)
        let r3 = p1.isSuperpath(of: p1)
        let r4 = b1.isSuperpath(of: b1)
        let r5 = i.isSuperpath(of: i)
        #expect(r1)
        #expect(r2)
        #expect(r3)
        #expect(r4)
        #expect(r5)
    }

    // MARK: Phase 3: SelfHop is NOT a universal prefix

    // Phase 3: SelfHop is just a regular PathHopID token — NOT a universal identity prefix.
    // gp1 (SelfHop) is only a prefix of paths that also start with SelfHop. Cut-elimination
    // of identity hops (making SelfHop a true universal prefix) is planned for Phase 5+.
    // These tests verify the correct Phase-3 semantics: SelfHop is unrelated to other hops.

    @Test
    func selfHop_isNotSuperpath_of_b3() {
        let gp1 = makeGP1()
        let b3 = makeB3()
        let result = gp1.isSuperpath(of: b3)
        #expect(!result) // SelfHop ≠ GrandParent.Base3Hop
    }

    @Test
    func selfHop_isNotSuperpath_of_p1() {
        let gp1 = makeGP1()
        let p1 = makeP1()
        let result = gp1.isSuperpath(of: p1)
        #expect(!result) // SelfHop ≠ GrandParent.Parent1Hop
    }

    @Test
    func selfHop_isNotSuperpath_of_b1() {
        let gp1 = makeGP1()
        let b1 = makeB1()
        let result = gp1.isSuperpath(of: b1)
        #expect(!result) // SelfHop ≠ GrandParent.Parent1Hop
    }

    @Test
    func selfHop_isNotSuperpath_of_i() {
        let gp1 = makeGP1()
        let i = makeI()
        let result = gp1.isSuperpath(of: i)
        #expect(!result) // SelfHop ≠ GrandParent.Parent1Hop
    }

    @Test
    func selfHop_isSuperpath_of_itself() {
        let gp1 = makeGP1()
        let result = gp1.isSuperpath(of: gp1)
        #expect(result) // reflexive
    }

    // MARK: p1 is superpath of b1 and i, not of b3

    @Test
    func p1_isSuperpath_of_b1() {
        let p1 = makeP1()
        let b1 = makeB1()
        let result = p1.isSuperpath(of: b1)
        #expect(result)
    }

    @Test
    func p1_isSuperpath_of_i() {
        let p1 = makeP1()
        let i = makeI()
        let result = p1.isSuperpath(of: i)
        #expect(result)
    }

    @Test
    func p1_isNotSuperpath_of_b3() {
        let p1 = makeP1()
        let b3 = makeB3()
        let result = p1.isSuperpath(of: b3)
        #expect(!result)
    }

    // MARK: b1 is superpath of i, not of p1 or b3

    @Test
    func b1_isSuperpath_of_i() {
        let b1 = makeB1()
        let i = makeI()
        let result = b1.isSuperpath(of: i)
        #expect(result)
    }

    @Test
    func b1_isNotSuperpath_of_p1() {
        let b1 = makeB1()
        let p1 = makeP1()
        let result = b1.isSuperpath(of: p1)
        #expect(!result)
    }

    @Test
    func b1_isNotSuperpath_of_b3() {
        let b1 = makeB1()
        let b3 = makeB3()
        let result = b1.isSuperpath(of: b3)
        #expect(!result)
    }

    // MARK: b3 is superpath of nothing except itself

    @Test
    func b3_isNotSuperpath_of_p1() {
        let b3 = makeB3()
        let p1 = makeP1()
        let result = b3.isSuperpath(of: p1)
        #expect(!result)
    }

    @Test
    func b3_isNotSuperpath_of_b1() {
        let b3 = makeB3()
        let b1 = makeB1()
        let result = b3.isSuperpath(of: b1)
        #expect(!result)
    }

    @Test
    func b3_isNotSuperpath_of_i() {
        let b3 = makeB3()
        let i = makeI()
        let result = b3.isSuperpath(of: i)
        #expect(!result)
    }

    // MARK: isSubpath is the inverse relation

    @Test
    func i_isSubpath_of_p1_b1_notGP1() {
        // Phase 3: i is a subpath of p1 and b1 (shared prefix chain), but NOT of gp1 (SelfHop).
        let gp1 = makeGP1()
        let p1 = makeP1()
        let b1 = makeB1()
        let i = makeI()
        let r1 = i.isSubpath(of: gp1) // SelfHop ≠ Parent1Hop → false
        let r2 = i.isSubpath(of: p1)
        let r3 = i.isSubpath(of: b1)
        let r4 = i.isSubpath(of: i)
        #expect(!r1) // Phase 3: SelfHop is not a prefix of Parent1Hop chain
        #expect(r2)
        #expect(r3)
        #expect(r4) // reflexive
    }

    @Test
    func b3_isSubpath_only_of_itself() {
        // Phase 3: b3 is only a subpath of itself — SelfHop is not its ancestor in Phase 3.
        // (gp1 uses SelfHop which is unrelated to GrandParent.Base3Hop in Phase 3.)
        let gp1 = makeGP1()
        let b3 = makeB3()
        let p1 = makeP1()
        let b1 = makeB1()
        let i = makeI()
        let r1 = b3.isSubpath(of: gp1) // SelfHop ≠ Base3Hop → false
        let r2 = b3.isSubpath(of: b3)
        let r3 = b3.isSubpath(of: p1)
        let r4 = b3.isSubpath(of: b1)
        let r5 = b3.isSubpath(of: i)
        #expect(!r1) // Phase 3: SelfHop is not a prefix of Base3Hop
        #expect(r2)
        #expect(!r3)
        #expect(!r4)
        #expect(!r5)
    }

    // MARK: Partial order properties

    @Test
    func antisymmetry_p1_and_b1() {
        let p1 = makeP1()
        let b1 = makeB1()
        let p1SuperOfB1 = p1.isSuperpath(of: b1)
        let b1SuperOfP1 = b1.isSuperpath(of: p1)
        #expect(p1SuperOfB1)
        #expect(!b1SuperOfP1)
    }

    @Test
    func transitivity_gp1_to_p1_to_i() {
        // Phase 3: gp1 (SelfHop) is NOT a prefix of p1 (GrandParent.Parent1Hop).
        // Transitivity holds in the non-SelfHop chain: p1 → b1 → i.
        let gp1 = makeGP1()
        let p1 = makeP1()
        let b1 = makeB1()
        let i = makeI()
        let gp1SuperOfP1 = gp1.isSuperpath(of: p1) // false: SelfHop ≠ Parent1Hop
        let p1SuperOfI = p1.isSuperpath(of: i)
        let gp1SuperOfI = gp1.isSuperpath(of: i) // false: SelfHop ≠ Parent1Hop
        let p1SuperOfB1 = p1.isSuperpath(of: b1)
        let b1SuperOfI = b1.isSuperpath(of: i)
        #expect(!gp1SuperOfP1) // Phase 3: SelfHop is not a universal prefix
        #expect(p1SuperOfI)
        #expect(!gp1SuperOfI) // Phase 3: SelfHop is not a universal prefix
        // Transitivity via non-SelfHop chain:
        #expect(p1SuperOfB1)
        #expect(b1SuperOfI)
        // p1 ⊒ b1 ⊒ i ⇒ p1 ⊒ i (verified via p1SuperOfI above)
    }

    @Test
    func transitivity_p1_to_b1_to_i() {
        let p1 = makeP1()
        let b1 = makeB1()
        let i = makeI()
        let p1SuperOfB1 = p1.isSuperpath(of: b1)
        let b1SuperOfI = b1.isSuperpath(of: i)
        let p1SuperOfI = p1.isSuperpath(of: i)
        #expect(p1SuperOfB1)
        #expect(b1SuperOfI)
        #expect(p1SuperOfI)
    }

    // MARK: Operators (>=, <=, >, <) using direct constructions with hopID

    @Test
    func operators_greaterThanOrEqual_reflexive() {
        let gp1 = InductiveKeyPath.Leaf(step: \GrandParent.self, hopID: PathHopID(SelfHop.self))
        let p1 = InductiveKeyPath.Leaf(step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self))
        let i = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
                tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
            )
        )
        #expect(gp1 >=~ gp1)
        #expect(p1 >=~ p1)
        #expect(i >=~ i)
    }

    @Test
    func operators_lessThanOrEqual_reflexive() {
        let gp1 = InductiveKeyPath.Leaf(step: \GrandParent.self, hopID: PathHopID(SelfHop.self))
        let i = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
                tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
            )
        )
        #expect(gp1 <=~ gp1)
        #expect(i <=~ i)
    }

    @Test
    func operators_greaterThanOrEqual_order() {
        // Phase 3: SelfHop is NOT a universal prefix. Use the p1→b1→i chain without gp1.
        let p1 = InductiveKeyPath.Leaf(step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self))
        let b1 = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self))
        )
        let i = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
                tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
            )
        )
        #expect(p1 >=~ b1)
        #expect(p1 >=~ i)
        #expect(b1 >=~ i)
        #expect(!(i >=~ p1))
        #expect(!(b1 >=~ p1))
        // gp1 (SelfHop) is unrelated to p1/b1/i chains:
        let gp1 = InductiveKeyPath.Leaf(step: \GrandParent.self, hopID: PathHopID(SelfHop.self))
        #expect(!(gp1 >=~ p1)) // SelfHop ≠ Parent1Hop
        #expect(!(p1 >=~ gp1)) // Parent1Hop ≠ SelfHop
    }

    @Test
    func operators_lessThanOrEqual_order() {
        // Phase 3: SelfHop is NOT a prefix of non-SelfHop paths. Use p1→b1→i chain.
        let p1 = InductiveKeyPath.Leaf(step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self))
        let b1 = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self))
        )
        let i = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
                tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
            )
        )
        #expect(i <=~ b1)
        #expect(i <=~ p1)
        #expect(b1 <=~ p1)
        #expect(!(p1 <=~ i))
        #expect(!(p1 <=~ b1))
        // gp1 (SelfHop) is unrelated to p1/b1/i chains:
        let gp1 = InductiveKeyPath.Leaf(step: \GrandParent.self, hopID: PathHopID(SelfHop.self))
        #expect(!(i <=~ gp1)) // SelfHop ≠ Parent1Hop
        #expect(!(gp1 <=~ p1)) // SelfHop ≠ Parent1Hop
    }

    @Test
    func operators_strictGreaterThan() {
        // Phase 3: SelfHop is NOT strictly > non-SelfHop paths. Use p1→b1→i chain.
        let p1 = InductiveKeyPath.Leaf(step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self))
        let b1 = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self))
        )
        let i = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
                tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
            )
        )
        #expect(p1 >~ b1)
        #expect(p1 >~ i)
        #expect(b1 >~ i)
        #expect(!(p1 >~ p1)) // not strict
        #expect(!(i >~ p1))
        // gp1 (SelfHop) is not > non-SelfHop:
        let gp1 = InductiveKeyPath.Leaf(step: \GrandParent.self, hopID: PathHopID(SelfHop.self))
        #expect(!(gp1 >~ p1)) // SelfHop ≠ Parent1Hop
        #expect(!(gp1 >~ gp1)) // not strict
    }

    @Test
    func operators_strictLessThan() {
        // Phase 3: i < gp1 is FALSE (SelfHop ≠ Parent1Hop). Use p1→b1→i chain.
        let p1 = InductiveKeyPath.Leaf(step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self))
        let b1 = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self))
        )
        let i = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
                tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
            )
        )
        #expect(i <~ b1)
        #expect(i <~ p1)
        #expect(b1 <~ p1)
        #expect(!(i <~ i)) // not strict
        // gp1 (SelfHop) is not related to p1 or i:
        let gp1 = InductiveKeyPath.Leaf(step: \GrandParent.self, hopID: PathHopID(SelfHop.self))
        #expect(!(i <~ gp1)) // SelfHop ≠ Parent1Hop
        #expect(!(gp1 <~ p1)) // SelfHop ≠ Parent1Hop
    }
}
