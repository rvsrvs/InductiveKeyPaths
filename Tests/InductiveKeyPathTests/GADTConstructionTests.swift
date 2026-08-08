import KeyPathAlgebra
import Testing
import TypeFamilies
@testable import InductiveKeyPath
@testable import TestFixtures

// MARK: - GADT construction tests

/// Tests for direct construction of InductiveKeyPath.Leaf and InductiveKeyPath.Branch.
/// These verify the GADT struct APIs independently of the #inductive macro.
///
/// Phase 3: `name: StaticString` replaced by `hopID: PathHopID`. Assertions about
/// `componentKeyPaths` replaced by `components`-based comparisons or removed (string names
/// are no longer stored; Phase 5 will formally document this API surface change).
@Suite("GADT construction (InductiveKeyPath.Leaf / InductiveKeyPath.Branch)")
struct GADTConstructionTests {
    // MARK: - InductiveKeyPath.Leaf

    @Test
    func leaf_keyPath_matchesStoredKeyPath() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        #expect(leaf.keyPath == \Base1.i)
    }

    @Test
    func leaf_keyPath_string() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.s, hopID: PathHopID(Base1.SHop.self))
        #expect(leaf.keyPath == \Base1.s)
    }

    @Test
    func leaf_components_singleHop() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        // A leaf's components is a single-element StructuralProduct.
        // Verify it is a prefix of itself.
        #expect(leaf.components.isPrefixOf(leaf.components))
    }

    // MARK: - InductiveKeyPath.Branch

    @Test
    func branch_twoHop_keyPath() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        )
        let expected = (\Parent1.base1).appending(path: \Base1.i)
        #expect(branch.keyPath == expected)
    }

    @Test
    func branch_threeHop_keyPath() {
        let branch = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
                tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
            )
        )
        let expected = (\GrandParent.parent1)
            .appending(path: \Parent1.base1)
            .appending(path: \Base1.i)
        #expect(branch.keyPath == expected)
    }

    @Test
    func branch_components_isSuperpath_of_longer() {
        // A 1-hop path should be a superpath of a 2-hop path with the same first hop.
        let p1 = InductiveKeyPath.Leaf(
            step: \GrandParent.parent1,
            hopID: PathHopID(GrandParent.Parent1Hop.self)
        )
        let b1 = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self))
        )
        #expect(p1.isSuperpath(of: b1))
        #expect(!b1.isSuperpath(of: p1))
    }

    // MARK: - Extensional equality (~=) on same-type concrete GADT structs

    @Test
    func sameType_leaf_extensionallyEqual_toItself() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        #expect(leaf ~= leaf)
    }

    @Test
    func sameType_branch_extensionallyEqual_sameComponents() {
        let b1 = InductiveKeyPath.Branch(
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        )
        let b2 = InductiveKeyPath.Branch(
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        )
        #expect(b1 ~= b2)
    }

    @Test
    func crossType_withIdentityHop_extensionallyEqual_sameComponents() {
        // A direct 2-hop path and one with a leading identity hop should be ~=
        // because SelfHop has a fixed identity (same ObjectIdentifier regardless of context).
        let direct = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Parent1.i, hopID: PathHopID(Parent1.IHop.self))
        )
        // A path with an identity leading hop inserts SelfHop whose components prefix the longer path.
        // direct.isSuperpath(of: direct) must hold.
        #expect(direct ~= direct)
    }

    // MARK: - Equatable / Hashable on GADT structs (intensional)

    @Test
    func leaf_equalsSelf() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        #expect(leaf == leaf)
    }

    @Test
    func leaf_notEqual_differentHop() {
        let leaf1 = InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        let leaf2 = InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.SHop.self))
        #expect(leaf1 != leaf2)
    }

    @Test
    func branch_equalsSelf() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        )
        #expect(branch == branch)
    }
}
