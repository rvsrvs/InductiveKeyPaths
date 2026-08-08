import InductiveKeyPath
import Testing
import TypeFamilies
@testable import TestFixtures

// MARK: - InductiveKeyPath match and fold tests

// Phase 3: `name: StaticString` replaced by `hopID: PathHopID`. `componentKeyPaths` (string-based)
// fold closures replaced by `components.isPrefixOf`-based checks.

@Suite("InductiveKeyPath.Match — match computed property")
struct InductiveKeyPathMatchTests {
    // MARK: Leaf.match is .leaf

    @Test
    func leaf_match_isLeafCase() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        switch leaf.match {
            case .leaf: break
            case .branch: Issue.record("Expected .leaf but got .branch")
        }
    }

    @Test
    func leaf_fold_passesLeafSelfToLeafClosure() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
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
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        )
        switch branch.match {
            case .branch: break
            case .leaf: Issue.record("Expected .branch but got .leaf")
        }
    }

    @Test
    func branch_fold_passesBranchSelf() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        )
        var invoked = false
        branch.fold(
            leaf: { _ in },
            branch: { _ in invoked = true }
        )
        #expect(invoked)
    }
}

@Suite("InductiveKeyPath.Match — fold catamorphism")
struct InductiveKeyPathFoldTests {
    // MARK: fold on a leaf invokes the leaf closure

    @Test
    func fold_onLeaf_invokesLeafClosure() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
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
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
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
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        let isPrefixOfItself = leaf.fold(
            leaf: { $0.components.isPrefixOf($0.components) },
            branch: { $0.components.isPrefixOf($0.components) }
        )
        #expect(isPrefixOfItself)
    }

    @Test
    func fold_onBranch_passesBranchValue() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        )
        let isPrefixOfItself = branch.fold(
            leaf: { $0.components.isPrefixOf($0.components) },
            branch: { $0.components.isPrefixOf($0.components) }
        )
        #expect(isPrefixOfItself)
    }
}

@Suite("InductiveKeyPath.Match — exhaustive switch (no default)")
struct InductiveKeyPathMatchExhaustiveTests {
    @Test
    func switch_onLeafMatch_isExhaustiveWithoutDefault() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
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
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        )
        var sawBranch = false
        switch branch.match {
            case .leaf: break
            case .branch: sawBranch = true
        }
        #expect(sawBranch)
    }
}
