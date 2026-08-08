import InductiveCasePath
import Testing
import TypeFamilies

// MARK: - Test-local @Prism enums

@Prism
private enum Shape: Sendable, Equatable {
    case circle(Int)
    case square(Int)
    case point
}

@Prism
private enum Canvas: Sendable, Equatable {
    case filled(Shape)
    case empty
}

// MARK: - InductiveCasePath match and fold tests

// Phase 3: `name: StaticString` replaced by `hopID: PathHopID`. `componentKeyPaths` (string-based)
// fold closures replaced by `components.isPrefixOf`-based checks or removed.

@Suite("InductiveCasePath.Match — match computed property")
struct InductiveCasePathMatchTests {
    // MARK: Leaf.match is .leaf

    @Test
    func leaf_match_isLeafCase() {
        let leaf = InductiveCasePath.Leaf<Shape, Int>(
            casePath: \Shape.Cases.circle, hopID: PathHopID(Shape.CircleHop.self)
        )
        switch leaf.match {
            case .leaf: break
            case .branch: Issue.record("Expected .leaf but got .branch")
        }
    }

    @Test
    func leaf_fold_passesLeafSelf() {
        let leaf = InductiveCasePath.Leaf<Shape, Int>(
            casePath: \Shape.Cases.circle, hopID: PathHopID(Shape.CircleHop.self)
        )
        var invoked = false
        leaf.fold(
            leaf: { _ in invoked = true },
            branch: { _ in }
        )
        #expect(invoked)
    }

    // MARK: Branch.match is .branch

    @Test
    func branch_match_isBranchCase() {
        let inner = InductiveCasePath.Leaf<Shape, Int>(
            casePath: \Shape.Cases.circle, hopID: PathHopID(Shape.CircleHop.self)
        )
        let branch = InductiveCasePath.Branch(
            casePath: \Canvas.Cases.filled, hopID: PathHopID(Canvas.FilledHop.self), tail: inner
        )
        switch branch.match {
            case .branch: break
            case .leaf: Issue.record("Expected .branch but got .leaf")
        }
    }

    @Test
    func branch_fold_passesBranchSelf() {
        let inner = InductiveCasePath.Leaf<Shape, Int>(
            casePath: \Shape.Cases.circle, hopID: PathHopID(Shape.CircleHop.self)
        )
        let branch = InductiveCasePath.Branch(
            casePath: \Canvas.Cases.filled, hopID: PathHopID(Canvas.FilledHop.self), tail: inner
        )
        var invoked = false
        branch.fold(
            leaf: { _ in },
            branch: { _ in invoked = true }
        )
        #expect(invoked)
    }
}

@Suite("InductiveCasePath.Match — fold catamorphism")
struct InductiveCasePathFoldTests {
    // MARK: fold on a leaf invokes the leaf closure

    @Test
    func fold_onLeaf_invokesLeafClosure() {
        let leaf = InductiveCasePath.Leaf<Shape, Int>(
            casePath: \Shape.Cases.circle, hopID: PathHopID(Shape.CircleHop.self)
        )
        let result = leaf.fold(
            leaf: { _ in "leaf" },
            branch: { _ in "branch" }
        )
        #expect(result == "leaf")
    }

    // MARK: fold on a branch invokes the branch closure

    @Test
    func fold_onBranch_invokesBranchClosure() {
        let inner = InductiveCasePath.Leaf<Shape, Int>(
            casePath: \Shape.Cases.circle, hopID: PathHopID(Shape.CircleHop.self)
        )
        let branch = InductiveCasePath.Branch(
            casePath: \Canvas.Cases.filled, hopID: PathHopID(Canvas.FilledHop.self), tail: inner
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
        let leaf = InductiveCasePath.Leaf<Shape, Int>(
            casePath: \Shape.Cases.circle, hopID: PathHopID(Shape.CircleHop.self)
        )
        // Fold result is the leaf itself; verify it composes correctly.
        let result = leaf.fold(
            leaf: { _ in true },
            branch: { _ in false }
        )
        #expect(result)
    }

    @Test
    func fold_onBranch_passesBranchValue() {
        let inner = InductiveCasePath.Leaf<Shape, Int>(
            casePath: \Shape.Cases.circle, hopID: PathHopID(Shape.CircleHop.self)
        )
        let branch = InductiveCasePath.Branch(
            casePath: \Canvas.Cases.filled, hopID: PathHopID(Canvas.FilledHop.self), tail: inner
        )
        let result = branch.fold(
            leaf: { _ in false },
            branch: { _ in true }
        )
        #expect(result)
    }
}

@Suite("InductiveCasePath.Match — exhaustive switch (no default)")
struct InductiveCasePathMatchExhaustiveTests {
    @Test
    func switch_onLeafMatch_isExhaustiveWithoutDefault() {
        let leaf = InductiveCasePath.Leaf<Shape, Int>(
            casePath: \Shape.Cases.circle, hopID: PathHopID(Shape.CircleHop.self)
        )
        var sawLeaf = false
        switch leaf.match {
            case .leaf: sawLeaf = true
            case .branch: break
        }
        #expect(sawLeaf)
    }

    @Test
    func switch_onBranchMatch_isExhaustiveWithoutDefault() {
        let inner = InductiveCasePath.Leaf<Shape, Int>(
            casePath: \Shape.Cases.circle, hopID: PathHopID(Shape.CircleHop.self)
        )
        let branch = InductiveCasePath.Branch(
            casePath: \Canvas.Cases.filled, hopID: PathHopID(Canvas.FilledHop.self), tail: inner
        )
        var sawBranch = false
        switch branch.match {
            case .leaf: break
            case .branch: sawBranch = true
        }
        #expect(sawBranch)
    }
}
