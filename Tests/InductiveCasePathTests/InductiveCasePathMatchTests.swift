import InductiveCasePath
import Testing
import TypeFamilies

// MARK: - Test-local @Prism enums (reuse Color/Pixel from InductiveCasePathTests.swift is not possible

// across files without a shared fixture; define minimal local ones here)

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

@Suite("InductiveCasePath.Match — match computed property")
struct InductiveCasePathMatchTests {
    // MARK: Leaf.match is .leaf

    @Test
    func leaf_match_isLeafCase() {
        let leaf = InductiveCasePath.Leaf<Shape, Int>(casePath: \Shape.Cases.circle, name: "circle")
        switch leaf.match {
            case .leaf: break
            case .branch: Issue.record("Expected .leaf but got .branch")
        }
    }

    @Test
    func leaf_fold_passesLeafSelfToLeafClosure() {
        let leaf = InductiveCasePath.Leaf<Shape, Int>(casePath: \Shape.Cases.circle, name: "circle")
        let components = leaf.fold(
            leaf: { $0.componentKeyPaths },
            branch: { $0.componentKeyPaths }
        )
        #expect(components == ["circle"])
    }

    // MARK: Branch.match is .branch

    @Test
    func branch_match_isBranchCase() {
        let inner = InductiveCasePath.Leaf<Shape, Int>(casePath: \Shape.Cases.circle, name: "circle")
        let branch = InductiveCasePath.Branch(casePath: \Canvas.Cases.filled, name: "filled", tail: inner)
        switch branch.match {
            case .branch: break
            case .leaf: Issue.record("Expected .branch but got .leaf")
        }
    }

    @Test
    func branch_fold_passesBranchSelfWithCorrectComponentKeyPaths() {
        let inner = InductiveCasePath.Leaf<Shape, Int>(casePath: \Shape.Cases.circle, name: "circle")
        let branch = InductiveCasePath.Branch(casePath: \Canvas.Cases.filled, name: "filled", tail: inner)
        let components = branch.fold(
            leaf: { _ in [String]() },
            branch: { $0.componentKeyPaths }
        )
        #expect(components == ["filled", "circle"])
    }
}

@Suite("InductiveCasePath.Match — fold catamorphism")
struct InductiveCasePathFoldTests {
    // MARK: fold on a leaf invokes the leaf closure

    @Test
    func fold_onLeaf_invokesLeafClosure() {
        let leaf = InductiveCasePath.Leaf<Shape, Int>(casePath: \Shape.Cases.circle, name: "circle")
        let result = leaf.fold(
            leaf: { _ in "leaf" },
            branch: { _ in "branch" }
        )
        #expect(result == "leaf")
    }

    // MARK: fold on a branch invokes the branch closure

    @Test
    func fold_onBranch_invokesBranchClosure() {
        let inner = InductiveCasePath.Leaf<Shape, Int>(casePath: \Shape.Cases.circle, name: "circle")
        let branch = InductiveCasePath.Branch(casePath: \Canvas.Cases.filled, name: "filled", tail: inner)
        let result = branch.fold(
            leaf: { _ in "leaf" },
            branch: { _ in "branch" }
        )
        #expect(result == "branch")
    }

    // MARK: fold passes the correct associated value

    @Test
    func fold_onLeaf_passesLeafValue() {
        let leaf = InductiveCasePath.Leaf<Shape, Int>(casePath: \Shape.Cases.circle, name: "circle")
        let components = leaf.fold(
            leaf: { $0.componentKeyPaths },
            branch: { $0.componentKeyPaths }
        )
        #expect(components == ["circle"])
    }

    @Test
    func fold_onBranch_passesBranchValue() {
        let inner = InductiveCasePath.Leaf<Shape, Int>(casePath: \Shape.Cases.circle, name: "circle")
        let branch = InductiveCasePath.Branch(casePath: \Canvas.Cases.filled, name: "filled", tail: inner)
        let components = branch.fold(
            leaf: { $0.componentKeyPaths },
            branch: { $0.componentKeyPaths }
        )
        #expect(components == ["filled", "circle"])
    }
}

@Suite("InductiveCasePath.Match — exhaustive switch (no default)")
struct InductiveCasePathMatchExhaustiveTests {
    @Test
    func switch_onLeafMatch_isExhaustiveWithoutDefault() {
        let leaf = InductiveCasePath.Leaf<Shape, Int>(casePath: \Shape.Cases.circle, name: "circle")
        var sawLeaf = false
        switch leaf.match {
            case .leaf: sawLeaf = true
            case .branch: break
        }
        #expect(sawLeaf)
    }

    @Test
    func switch_onBranchMatch_isExhaustiveWithoutDefault() {
        let inner = InductiveCasePath.Leaf<Shape, Int>(casePath: \Shape.Cases.circle, name: "circle")
        let branch = InductiveCasePath.Branch(casePath: \Canvas.Cases.filled, name: "filled", tail: inner)
        var sawBranch = false
        switch branch.match {
            case .leaf: break
            case .branch: sawBranch = true
        }
        #expect(sawBranch)
    }
}

@Suite("AnyInductiveCasePath — match reflects erased element")
struct AnyInductiveCasePathMatchTests {
    @Test
    func anyFromLeaf_match_isLeaf() {
        let leaf = InductiveCasePath.Leaf<Shape, Int>(casePath: \Shape.Cases.circle, name: "circle")
        let erased = AnyInductiveCasePath(leaf)
        switch erased.match {
            case .leaf: break
            case .branch: Issue.record("AnyInductiveCasePath from Leaf should have .leaf match")
        }
    }

    @Test
    func anyFromBranch_match_isBranch() {
        let inner = InductiveCasePath.Leaf<Shape, Int>(casePath: \Shape.Cases.circle, name: "circle")
        let branch = InductiveCasePath.Branch(casePath: \Canvas.Cases.filled, name: "filled", tail: inner)
        let erased = AnyInductiveCasePath(branch)
        switch erased.match {
            case .branch: break
            case .leaf: Issue.record("AnyInductiveCasePath from Branch should have .branch match")
        }
    }

    @Test
    func anyFromLeaf_fold_invokesLeafClosure() {
        let leaf = InductiveCasePath.Leaf<Shape, Int>(casePath: \Shape.Cases.circle, name: "circle")
        let erased = AnyInductiveCasePath(leaf)
        let result = erased.fold(leaf: { _ in true }, branch: { _ in false })
        #expect(result)
    }

    @Test
    func anyFromBranch_fold_invokesBranchClosure() {
        let inner = InductiveCasePath.Leaf<Shape, Int>(casePath: \Shape.Cases.circle, name: "circle")
        let branch = InductiveCasePath.Branch(casePath: \Canvas.Cases.filled, name: "filled", tail: inner)
        let erased = AnyInductiveCasePath(branch)
        let result = erased.fold(leaf: { _ in false }, branch: { _ in true })
        #expect(result)
    }
}
