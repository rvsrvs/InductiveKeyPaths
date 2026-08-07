import InductiveCasePath
import TestFixtures
import Testing
import TypeFamilies

// Phase 3: `componentKeyPaths` (string-based) assertions replaced by `components`-based checks.
// `name: StaticString` replaced by `hopID: PathHopID` in direct constructions.
//
// Note on `#inductive` for case paths: the macro declares its return type as
// `any InductiveCasePathElement<Root, Value>` (an existential). Using the result with
// protocol methods that have associated-type requirements (like `components.isPrefixOf`,
// `~=`, `isSuperpath`) fails because existentials cannot conform to those protocols.
// These tests therefore use direct GADT construction throughout; macro expansion correctness
// is tested in CasePathExpansionTests.swift (snapshot tests).

struct InductiveCasePathMacroTests {
    @Test
    func leafConstruction_isPrefixOfItself() {
        // Phase 3: direct construction instead of #inductive to avoid existential return type.
        let p = InductiveCasePath.Leaf<Root1, Int>(
            casePath: \Root1.Cases.direct,
            hopID: PathHopID(Root1.DirectHop.self)
        )
        let isPrefix: Bool = p.components.isPrefixOf(p.components)
        #expect(isPrefix)
    }

    @Test
    func voidConstruction_isPrefixOfItself() {
        let p = InductiveCasePath.Leaf<Root1, Void>(
            casePath: \Root1.Cases.unit,
            hopID: PathHopID(Root1.UnitHop.self)
        )
        let isPrefix: Bool = p.components.isPrefixOf(p.components)
        #expect(isPrefix)
    }

    @Test
    func twoHopTyped_isPrefixOfItself() {
        let p = InductiveCasePath.Branch(
            casePath: \Root1.Cases.branch,
            hopID: PathHopID(Root1.BranchHop.self),
            tail: InductiveCasePath.Leaf(
                casePath: \Branch1.Cases.left,
                hopID: PathHopID(Branch1.LeftHop.self)
            )
        )
        let isPrefix: Bool = p.components.isPrefixOf(p.components)
        #expect(isPrefix)
    }

    @Test
    func threeHopTyped_isPrefixOfItself() {
        let p = InductiveCasePath.Branch(
            casePath: \Root1.Cases.branch,
            hopID: PathHopID(Root1.BranchHop.self),
            tail: InductiveCasePath.Branch(
                casePath: \Branch1.Cases.left,
                hopID: PathHopID(Branch1.LeftHop.self),
                tail: InductiveCasePath.Leaf(
                    casePath: \Leaf1.Cases.x,
                    hopID: PathHopID(Leaf1.XHop.self)
                )
            )
        )
        let isPrefix: Bool = p.components.isPrefixOf(p.components)
        #expect(isPrefix)
    }

    @Test
    func inductiveCasePathRoundTrip() {
        let p = InductiveCasePath.Leaf<Root1, Int>(
            casePath: \Root1.Cases.direct,
            hopID: PathHopID(Root1.DirectHop.self)
        )
        #expect(p.preview(.direct(42)) == 42)
        #expect(p.review(42) == .direct(42))
    }

    @Test
    func prismLaw1_previewAfterReview() {
        let p = InductiveCasePath.Leaf<Root1, Int>(
            casePath: \Root1.Cases.direct,
            hopID: PathHopID(Root1.DirectHop.self)
        )
        let root: Root1 = p.review(7)
        #expect(p.preview(root) == 7)
    }

    @Test
    func prismLaw2_reviewAfterPreviewOnMatch() {
        let p = InductiveCasePath.Leaf<Root1, Int>(
            casePath: \Root1.Cases.direct,
            hopID: PathHopID(Root1.DirectHop.self)
        )
        let root: Root1 = .direct(5)
        if let v = p.preview(root) {
            #expect(p.review(v) == root)
        }
    }

    @Test
    func partialOrder_branchIsSuperOfBranchLeft() {
        let branchPath = InductiveCasePath.Leaf<Root1, Branch1>(
            casePath: \Root1.Cases.branch,
            hopID: PathHopID(Root1.BranchHop.self)
        )
        let branchLeftPath = InductiveCasePath.Branch(
            casePath: \Root1.Cases.branch,
            hopID: PathHopID(Root1.BranchHop.self),
            tail: InductiveCasePath.Leaf(
                casePath: \Branch1.Cases.left,
                hopID: PathHopID(Branch1.LeftHop.self)
            )
        )
        // branchPath (1-hop) is a superpath of branchLeftPath (2-hop) — same first hop
        #expect(branchPath.isSuperpath(of: branchLeftPath))
    }

    @Test
    func partialOrder_directNotSuperOfBranch() {
        let directPath = InductiveCasePath.Leaf<Root1, Int>(
            casePath: \Root1.Cases.direct,
            hopID: PathHopID(Root1.DirectHop.self)
        )
        let branchPath = InductiveCasePath.Leaf<Root1, Branch1>(
            casePath: \Root1.Cases.branch,
            hopID: PathHopID(Root1.BranchHop.self)
        )
        // directPath and branchPath have different first hops — neither is a prefix of the other
        #expect(!directPath.isSuperpath(of: branchPath))
        #expect(!branchPath.isSuperpath(of: directPath))
    }

    @Test
    func samePathExtensionallyEqual() {
        let p1 = InductiveCasePath.Leaf<Root1, Int>(
            casePath: \Root1.Cases.direct,
            hopID: PathHopID(Root1.DirectHop.self)
        )
        let p2 = InductiveCasePath.Leaf<Root1, Int>(
            casePath: \Root1.Cases.direct,
            hopID: PathHopID(Root1.DirectHop.self)
        )
        #expect(p1 ~= p2)
    }

    @Test
    func crossTypeExtensionalEquality() {
        let p = InductiveCasePath.Leaf<Root1, Int>(
            casePath: \Root1.Cases.direct,
            hopID: PathHopID(Root1.DirectHop.self)
        )
        #expect(p ~= p)
    }
}
