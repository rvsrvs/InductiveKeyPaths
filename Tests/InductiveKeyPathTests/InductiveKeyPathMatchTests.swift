import InductiveKeyPath
import Testing
@testable import TestFixtures

// MARK: - InductiveKeyPath match and fold tests

@Suite("InductiveKeyPath.Match — match computed property")
struct InductiveKeyPathMatchTests {
    // MARK: Leaf.match is .leaf

    @Test
    func leaf_match_isLeafCase() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        switch leaf.match {
            case .leaf: break
            case .branch: Issue.record("Expected .leaf but got .branch")
        }
    }

    @Test
    func leaf_fold_passesLeafSelfToLeafClosure() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        var invoked = false
        leaf.fold(
            leaf: { l in
                #expect(l == leaf)
                invoked = true
            },
            branch: { _ in }
        )
        #expect(invoked)
    }

    // MARK: Branch.match is .branch

    @Test
    func branch_match_isBranchCase() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        )
        switch branch.match {
            case .branch: break
            case .leaf: Issue.record("Expected .branch but got .leaf")
        }
    }

    @Test
    func branch_fold_passesBranchSelfWithCorrectComponentKeyPaths() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        )
        let components = branch.fold(
            leaf: { _ in [String]() },
            branch: { $0.componentKeyPaths }
        )
        #expect(components == ["base1", "i"])
    }
}

@Suite("InductiveKeyPath.Match — fold catamorphism")
struct InductiveKeyPathFoldTests {
    // MARK: fold on a leaf invokes the leaf closure

    @Test
    func fold_onLeaf_invokesLeafClosure() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        let result = leaf.fold(
            leaf: { _ in "leaf" },
            branch: { _ in "branch" }
        )
        #expect(result == "leaf")
    }

    // MARK: fold on a branch invokes the branch closure

    @Test
    func fold_onBranch_invokesBranchClosure() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        )
        let result = branch.fold(
            leaf: { _ in "leaf" },
            branch: { _ in "branch" }
        )
        #expect(result == "branch")
    }

    // MARK: fold passes the correct associated value

    @Test
    func fold_onLeaf_passesLeafValue() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        let components = leaf.fold(
            leaf: { $0.componentKeyPaths },
            branch: { $0.componentKeyPaths }
        )
        #expect(components == ["i"])
    }

    @Test
    func fold_onBranch_passesBranchValue() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        )
        let components = branch.fold(
            leaf: { $0.componentKeyPaths },
            branch: { $0.componentKeyPaths }
        )
        #expect(components == ["base1", "i"])
    }
}

@Suite("InductiveKeyPath.Match — exhaustive switch (no default)")
struct InductiveKeyPathMatchExhaustiveTests {
    @Test
    func switch_onLeafMatch_isExhaustiveWithoutDefault() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        var sawLeaf = false
        switch leaf.match {
            case .leaf: sawLeaf = true
            case .branch: break
        }
        #expect(sawLeaf)
    }

    @Test
    func switch_onBranchMatch_isExhaustiveWithoutDefault() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        )
        var sawBranch = false
        switch branch.match {
            case .leaf: break
            case .branch: sawBranch = true
        }
        #expect(sawBranch)
    }
}

@Suite("AnyInductiveKeyPath — match reflects erased element")
struct AnyInductiveKeyPathMatchTests {
    @Test
    func anyFromLeaf_match_isLeaf() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        let erased = AnyInductiveKeyPath(leaf)
        switch erased.match {
            case .leaf: break
            case .branch: Issue.record("AnyInductiveKeyPath from Leaf should have .leaf match")
        }
    }

    @Test
    func anyFromBranch_match_isBranch() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        )
        let erased = AnyInductiveKeyPath(branch)
        switch erased.match {
            case .branch: break
            case .leaf: Issue.record("AnyInductiveKeyPath from Branch should have .branch match")
        }
    }

    @Test
    func anyFromLeaf_fold_invokesLeafClosure() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        let erased = AnyInductiveKeyPath(leaf)
        let result = erased.fold(leaf: { _ in true }, branch: { _ in false })
        #expect(result)
    }

    @Test
    func anyFromBranch_fold_invokesBranchClosure() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        )
        let erased = AnyInductiveKeyPath(branch)
        let result = erased.fold(leaf: { _ in false }, branch: { _ in true })
        #expect(result)
    }
}
