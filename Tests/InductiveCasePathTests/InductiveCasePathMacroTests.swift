import InductiveCasePath
import TestFixtures
import Testing
import TypeFamilies

struct InductiveCasePathMacroTests {
    @Test
    func leafConstruction() {
        let p: InductiveCasePath<Root1, Never, Int> = #inductive(\Root1.Cases.direct)
        #expect(p.componentKeyPaths == ["direct"])
    }

    @Test
    func voidConstruction() {
        let p: InductiveCasePath<Root1, Never, Void> = #inductive(\Root1.Cases.unit)
        #expect(p.componentKeyPaths == ["unit"])
    }

    @Test
    func twoHopTyped() {
        let p: InductiveCasePath<Root1, Branch1, Leaf1> = #inductive(\Root1.Cases.branch.left)
        #expect(p.componentKeyPaths == ["branch", "left"])
    }

    @Test
    func threeHopTyped() {
        let p: InductiveCasePath<Root1, Branch1, Int> = #inductive(\Root1.Cases.branch.left.x)
        #expect(p.componentKeyPaths == ["branch", "left", "x"])
    }

    @Test
    func anyInductiveCasePathRoundTrip() {
        let p: AnyInductiveCasePath<Root1, Int> = #inductive(\Root1.Cases.direct)
        #expect(p.preview(.direct(42)) == 42)
        #expect(p.review(42) == .direct(42))
    }

    @Test
    func prismLaw1_previewAfterReview() {
        let p: InductiveCasePath<Root1, Never, Int> = #inductive(\Root1.Cases.direct)
        let root: Root1 = p.review(7)
        #expect(p.preview(root) == 7)
    }

    @Test
    func prismLaw2_reviewAfterPreviewOnMatch() {
        let p: InductiveCasePath<Root1, Never, Int> = #inductive(\Root1.Cases.direct)
        let root: Root1 = .direct(5)
        if let v = p.preview(root) {
            #expect(p.review(v) == root)
        }
    }

    @Test
    func partialOrder() {
        let directPath: InductiveCasePath<Root1, Never, Int> = #inductive(\Root1.Cases.direct)
        let branchPath: InductiveCasePath<Root1, Never, Branch1> = #inductive(\Root1.Cases.branch)
        let branchLeftPath: InductiveCasePath<Root1, Branch1, Leaf1> = #inductive(\Root1.Cases.branch.left)
        #expect(!directPath.isSuperpath(of: branchPath))
        #expect(branchPath.isSuperpath(of: branchLeftPath))
    }

    @Test
    func anyInductiveCasePathEquality() {
        let p1: AnyInductiveCasePath<Root1, Int> = #inductive(\Root1.Cases.direct)
        let p2: AnyInductiveCasePath<Root1, Int> = #inductive(\Root1.Cases.direct)
        #expect(p1 == p2)
    }

    @Test
    func crossTypeEquality() {
        let any: AnyInductiveCasePath<Root1, Int> = #inductive(\Root1.Cases.direct)
        let typed: InductiveCasePath<Root1, Never, Int> = #inductive(\Root1.Cases.direct)
        #expect(any == typed)
        #expect(typed == any)
    }
}
