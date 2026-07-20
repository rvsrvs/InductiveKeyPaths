import KeyPathAlgebra
import Testing
@testable import InductiveKeyPath
@testable import TestFixtures

// MARK: - GADT construction tests

/// Tests for direct construction of InductiveKeyPath.Leaf and InductiveKeyPath.Branch.
/// These verify the GADT struct APIs independently of the #inductive macro.
@Suite("GADT construction (InductiveKeyPath.Leaf / InductiveKeyPath.Branch)")
struct GADTConstructionTests {
    // MARK: - InductiveKeyPath.Leaf

    @Test
    func leaf_componentKeyPaths_singleName() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        #expect(leaf.componentKeyPaths == ["i"])
    }

    @Test
    func leaf_componentKeyPaths_identityIsEmpty() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.self, name: "self")
        #expect(leaf.componentKeyPaths.isEmpty)
    }

    @Test
    func leaf_keyPath_matchesStoredKeyPath() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        #expect(leaf.keyPath == \Base1.i)
    }

    @Test
    func leaf_keyPath_string() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.s, name: "s")
        #expect(leaf.keyPath == \Base1.s)
    }

    // MARK: - InductiveKeyPath.Branch

    @Test
    func branch_twoHop_componentKeyPaths() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        )
        #expect(branch.componentKeyPaths == ["base1", "i"])
    }

    @Test
    func branch_twoHop_keyPath() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        )
        let expected = (\Parent1.base1).appending(path: \Base1.i)
        #expect(branch.keyPath == expected)
    }

    @Test
    func branch_threeHop_componentKeyPaths() {
        let branch = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, name: "parent1",
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, name: "base1",
                tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
            )
        )
        #expect(branch.componentKeyPaths == ["parent1", "base1", "i"])
    }

    @Test
    func branch_identityLeading_componentKeyPaths_cutEliminated() {
        let branch = InductiveKeyPath.Branch(
            step: \GrandParent.self, name: "self",
            tail: InductiveKeyPath.Branch(
                step: \GrandParent.parent1, name: "parent1",
                tail: InductiveKeyPath.Leaf(step: \Parent1.base1, name: "base1")
            )
        )
        #expect(branch.componentKeyPaths == ["parent1", "base1"])
    }

    // MARK: - Extensional equality (~=) on same-type concrete GADT structs

    @Test
    func sameType_leaf_extensionallyEqual_toItself() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        #expect(leaf ~= leaf)
    }

    @Test
    func sameType_branch_extensionallyEqual_sameComponents() {
        let b1 = InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        )
        let b2 = InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        )
        #expect(b1 ~= b2)
    }

    @Test
    func crossType_withIdentityHop_extensionallyEqual_sameComponents() {
        let direct = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, name: "parent1",
            tail: InductiveKeyPath.Leaf(step: \Parent1.i, name: "i")
        )
        let withIdentity = InductiveKeyPath.Branch(
            step: \GrandParent.self, name: "self",
            tail: InductiveKeyPath.Branch(
                step: \GrandParent.parent1, name: "parent1",
                tail: InductiveKeyPath.Leaf(step: \Parent1.i, name: "i")
            )
        )
        #expect(direct ~= withIdentity)
        #expect(withIdentity ~= direct)
    }

    // MARK: - Equatable / Hashable on GADT structs (intensional)

    @Test
    func leaf_equalsSelf() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        #expect(leaf == leaf)
    }

    @Test
    func leaf_notEqual_differentRoot() {
        let leaf1 = InductiveKeyPath.Leaf(step: \Parent1.i, name: "i")
        let leaf2 = InductiveKeyPath.Leaf(step: \Parent1.i, name: "j")
        #expect(leaf1 != leaf2)
    }

    @Test
    func branch_equalsSelf() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        )
        #expect(branch == branch)
    }
}
