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

    // MARK: - AnyInductiveKeyPath erasure round-trip

    @Test
    func anyErasure_fromLeaf_componentKeyPaths() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        let erased = AnyInductiveKeyPath(leaf)
        #expect(erased.componentKeyPaths == ["i"])
    }

    @Test
    func anyErasure_fromLeaf_keyPath() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        let erased = AnyInductiveKeyPath(leaf)
        #expect(erased.keyPath == \Base1.i)
    }

    @Test
    func anyErasure_fromBranch_componentKeyPaths() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        )
        let erased = AnyInductiveKeyPath(branch)
        #expect(erased.componentKeyPaths == ["base1", "i"])
    }

    // MARK: - Cross-type == (AnyInductiveKeyPath == GADT struct)

    @Test
    func crossType_anyEqualsLeaf() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        let erased = AnyInductiveKeyPath(leaf)
        #expect(erased == leaf)
    }

    @Test
    func crossType_leafEqualsAny() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        let erased = AnyInductiveKeyPath(leaf)
        #expect(leaf == erased)
    }

    @Test
    func crossType_anyEqualsBranch() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        )
        let erased = AnyInductiveKeyPath(branch)
        #expect(erased == branch)
    }

    @Test
    func crossType_branchEqualsAny() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        )
        let erased = AnyInductiveKeyPath(branch)
        #expect(branch == erased)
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
