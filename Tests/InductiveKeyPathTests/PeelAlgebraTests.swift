import Testing
import TypeFamilies
@testable import InductiveKeyPath
@testable import TestFixtures

// MARK: - HopSequence structural path algebra tests

//
// Phase 3: the `@GADT`-emitted `_firstComponent`/`_dropFirstThen`/`_checkPrefix` peel is no longer
// generated (it relied on `name: StaticString` which is removed). `isSuperpath`/`isSubpath` now use
// `HopSequence.isPrefixOf` on `components`. These tests exercise the structural algebra on concrete
// `Leaf`/`Branch` values with `hopID:` constructions, matching the new zero-heap identity model.

@Suite("InductiveKeyPath structural path algebra (HopSequence)")
struct PeelAlgebraTests {
    // Fixture paths (concrete, no existential).
    // SelfHop = zero-byte identity token from TypeFamilies.
    // GrandParent.Parent1Hop, Parent1.Base1Hop, Base1.IHop from TestFixtures/FixtureHops.swift.

    private let gp1 = InductiveKeyPath.Leaf(
        step: \GrandParent.self, hopID: PathHopID(SelfHop.self)
    )
    private let b3 = InductiveKeyPath.Leaf(
        step: \GrandParent.base3, hopID: PathHopID(GrandParent.Base3Hop.self)
    )
    private let p1 = InductiveKeyPath.Leaf(
        step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self)
    )
    private let b1 = InductiveKeyPath.Branch(
        step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
        tail: InductiveKeyPath.Leaf(step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self))
    )
    private let i = InductiveKeyPath.Branch(
        step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
        tail: InductiveKeyPath.Branch(
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        )
    )

    // MARK: components - basic structure

    @Test
    func leaf_components_isPrefixOfItself() {
        #expect(p1.components.isPrefixOf(p1.components))
        #expect(b3.components.isPrefixOf(b3.components))
    }

    @Test
    func branch_components_isPrefixOfItself() {
        #expect(b1.components.isPrefixOf(b1.components))
        #expect(i.components.isPrefixOf(i.components))
    }

    // MARK: isSuperpath — reflexivity, prefix true, unrelated false (1/2/3-hop)

    @Test
    func superpath_reflexive() {
        #expect(gp1.isSuperpath(of: gp1))
        #expect(p1.isSuperpath(of: p1))
        #expect(b1.isSuperpath(of: b1))
        #expect(i.isSuperpath(of: i))
    }

    @Test
    func selfHop_isOnlyPrefixOfSelfHopPaths() {
        // Phase 3: SelfHop is just a regular PathHopID token — it is NOT a universal prefix.
        // Cut-elimination of identity hops (making SelfHop a true identity) is Phase 5+.
        // A SelfHop path is a prefix of itself (reflexive) but NOT of paths starting with
        // different hop tokens (GrandParent.Base3Hop, GrandParent.Parent1Hop, etc.).
        #expect(!gp1.isSuperpath(of: b3))
        #expect(!gp1.isSuperpath(of: p1))
        #expect(!gp1.isSuperpath(of: b1))
        #expect(!gp1.isSuperpath(of: i))
        // gp1 IS a superpath of itself (reflexive).
        #expect(gp1.isSuperpath(of: gp1))
    }

    @Test
    func superpath_properPrefix_true() {
        #expect(p1.isSuperpath(of: b1)) // 1-hop prefix of 2-hop
        #expect(p1.isSuperpath(of: i)) // 1-hop prefix of 3-hop
        #expect(b1.isSuperpath(of: i)) // 2-hop prefix of 3-hop
    }

    @Test
    func superpath_unrelated_false() {
        #expect(!p1.isSuperpath(of: b3)) // different first hop
        #expect(!b3.isSuperpath(of: p1))
        #expect(!b1.isSuperpath(of: b3))
    }

    @Test
    func superpath_longerIsNotPrefixOfShorter_false() {
        #expect(!b1.isSuperpath(of: p1)) // 2-hop is not a prefix of 1-hop
        #expect(!i.isSuperpath(of: p1)) // 3-hop is not a prefix of 1-hop
        #expect(!i.isSuperpath(of: b1)) // 3-hop is not a prefix of 2-hop
    }

    // MARK: isSubpath — the inverse relation

    @Test
    func subpath_isInverseOfSuperpath() {
        // Phase 3: SelfHop is NOT a universal prefix; gp1 (SelfHop) is not a superpath of i.
        // i is a subpath of p1 and b1 (which share its prefix); NOT of gp1 (SelfHop).
        #expect(!i.isSubpath(of: gp1))
        #expect(i.isSubpath(of: p1))
        #expect(i.isSubpath(of: b1))
        #expect(i.isSubpath(of: i)) // reflexive
        #expect(!p1.isSubpath(of: i)) // shorter is not a subpath of longer
    }

    // MARK: Partial-order properties

    @Test
    func antisymmetry() {
        #expect(p1.isSuperpath(of: b1))
        #expect(!b1.isSuperpath(of: p1))
    }

    @Test
    func transitivity() {
        // Phase 3: gp1 uses SelfHop (different from GrandParent.Parent1Hop) — not a prefix of p1.
        // Transitivity holds for non-SelfHop chains: p1 ⊑ b1 ⊑ i.
        #expect(!gp1.isSuperpath(of: p1)) // SelfHop ≠ Parent1Hop
        #expect(p1.isSuperpath(of: i))
        #expect(p1.isSuperpath(of: b1))
        #expect(b1.isSuperpath(of: i))
        // p1 ⊒ b1 ⊒ i ⇒ p1 ⊒ i (verified above)
    }
}
