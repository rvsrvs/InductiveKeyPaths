import InductiveCasePath
import TestFixtures
import Testing
import TypeFamilies

struct InductiveCasePathMacroTests {
    @Test
    func leafConstruction() {
        let p = #inductive(\Root1.Cases.direct)
        #expect(p.componentKeyPaths == ["direct"])
    }

    @Test
    func voidConstruction() {
        let p = #inductive(\Root1.Cases.unit)
        #expect(p.componentKeyPaths == ["unit"])
    }

    @Test
    func twoHopTyped() {
        let p = #inductive(\Root1.Cases.branch.left)
        #expect(p.componentKeyPaths == ["branch", "left"])
    }

    @Test
    func threeHopTyped() {
        let p = #inductive(\Root1.Cases.branch.left.x)
        #expect(p.componentKeyPaths == ["branch", "left", "x"])
    }

    @Test
    func inductiveCasePathRoundTrip() {
        let p = #inductive(\Root1.Cases.direct)
        #expect(p.preview(.direct(42)) == 42)
        #expect(p.review(42) == .direct(42))
    }

    @Test
    func prismLaw1_previewAfterReview() {
        let p = #inductive(\Root1.Cases.direct)
        let root: Root1 = p.review(7)
        #expect(p.preview(root) == 7)
    }

    @Test
    func prismLaw2_reviewAfterPreviewOnMatch() {
        let p = #inductive(\Root1.Cases.direct)
        let root: Root1 = .direct(5)
        if let v = p.preview(root) {
            #expect(p.review(v) == root)
        }
    }

    @Test
    func partialOrder() {
        let directPath = #inductive(\Root1.Cases.direct)
        let branchPath = #inductive(\Root1.Cases.branch)
        let branchLeftPath = #inductive(\Root1.Cases.branch.left)
        // directPath ["direct"] is NOT a prefix of branchPath ["branch"] → not superpath
        let directComponents = directPath.componentKeyPaths
        let branchComponents = branchPath.componentKeyPaths
        let branchLeftComponents = branchLeftPath.componentKeyPaths
        let directNotSuperOfBranch = !(directComponents.count <= branchComponents.count
            && zip(directComponents, branchComponents).allSatisfy { $0 == $1 })
        let branchIsSuperOfLeft = branchComponents.count <= branchLeftComponents.count
            && zip(branchComponents, branchLeftComponents).allSatisfy { $0 == $1 }
        #expect(directNotSuperOfBranch)
        #expect(branchIsSuperOfLeft)
    }

    @Test
    func samePathExtensionallyEqual() {
        let p1 = #inductive(\Root1.Cases.direct)
        let p2 = #inductive(\Root1.Cases.direct)
        #expect(p1.componentKeyPaths == p2.componentKeyPaths)
    }

    @Test
    func crossTypeExtensionalEquality() {
        let fromMacro = #inductive(\Root1.Cases.direct)
        let direct = InductiveCasePath.Leaf<Root1, Int>(casePath: \Root1.Cases.direct, name: "direct")
        let macroComponents = fromMacro.componentKeyPaths
        let directComponents = direct.componentKeyPaths
        #expect(macroComponents == directComponents)
        let directMatchesMacro = direct ~= fromMacro
        #expect(directMatchesMacro)
    }
}
