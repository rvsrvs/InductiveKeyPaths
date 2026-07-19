import InductiveCasePath
import Testing
import TypeFamilies

// MARK: - Test-local @Prism enums

@Prism
enum Color: Sendable, Equatable {
    case red(Int)
    case blue(Int)
    case transparent
}

@Prism
enum Pixel: Sendable, Equatable {
    case colored(Color)
    case grayscale(Int)
}

// MARK: - InductiveCasePath invariants (Q1–Q8 and Prism Laws)

@Suite("InductiveCasePath invariants (Q1–Q8)")
struct InductiveCasePathTests {
    // MARK: Q1 — Kleisli composition invariant

    @Test
    func q1_kleisliComposition_leaf() {
        let path = InductiveCasePath.Leaf<Color, Int>(casePath: \Color.Cases.red, name: "red")
        let root = Color.red(42)
        let ck = \Color.Cases.red
        let kleisli = root[case: ck]
        #expect(path.preview(root) == kleisli)
    }

    @Test
    func q1_kleisliComposition_branch() {
        let innerPath = InductiveCasePath.Leaf<Color, Int>(casePath: \Color.Cases.red, name: "red")
        let branchPath = InductiveCasePath.Branch(
            casePath: \Pixel.Cases.colored,
            name: "colored",
            tail: innerPath
        )
        let root = Pixel.colored(.red(42))
        let ck = \Pixel.Cases.colored
        let kleisli = root[case: ck].flatMap { innerPath.preview($0) }
        #expect(branchPath.preview(root) == kleisli)
    }

    // MARK: Q2 — componentKeyPaths count

    @Test
    func q2_leaf_componentCount_isOne() {
        let path = InductiveCasePath.Leaf<Color, Int>(casePath: \Color.Cases.red, name: "red")
        #expect(path.componentKeyPaths.count == 1)
    }

    @Test
    func q2_branch_componentCount_isTwo() {
        let innerPath = InductiveCasePath.Leaf<Color, Int>(casePath: \Color.Cases.red, name: "red")
        let branchPath = InductiveCasePath.Branch(
            casePath: \Pixel.Cases.colored,
            name: "colored",
            tail: innerPath
        )
        #expect(branchPath.componentKeyPaths.count == 2)
    }

    // MARK: Q3 — componentKeyPaths decomposition

    @Test
    func q3_leaf_decomposition() {
        let path = InductiveCasePath.Leaf<Color, Int>(casePath: \Color.Cases.red, name: "red")
        #expect(path.componentKeyPaths == ["red"])
    }

    @Test
    func q3_branch_decomposition() {
        let ck1: CasePath<Pixel, Color> = \Pixel.Cases.colored
        let ck2: CasePath<Color, Int> = \Color.Cases.red
        let innerPath = InductiveCasePath.Leaf<Color, Int>(casePath: ck2, name: "red")
        let branchPath = InductiveCasePath.Branch(casePath: ck1, name: "colored", tail: innerPath)
        #expect(branchPath.componentKeyPaths == ["colored", "red"])
    }

    // MARK: Q4 — extensional matching

    @Test
    func q4_extensionalEquality_sameComponents() {
        let path1 = InductiveCasePath.Leaf<Color, Int>(casePath: \Color.Cases.red, name: "red")
        let path2 = InductiveCasePath.Leaf<Color, Int>(casePath: \Color.Cases.red, name: "red")
        #expect(path1 ~= path2)
        #expect(path1.hashValue == path2.hashValue)
    }

    @Test
    func q4_extensionalInequality_differentComponents() {
        let path1 = InductiveCasePath.Leaf<Color, Int>(casePath: \Color.Cases.red, name: "red")
        let path2 = InductiveCasePath.Leaf<Color, Int>(casePath: \Color.Cases.blue, name: "blue")
        #expect(!(path1 ~= path2))
    }

    // MARK: Q5 — reflexivity

    @Test
    func q5_reflexivity() {
        let path = InductiveCasePath.Leaf<Color, Int>(casePath: \Color.Cases.red, name: "red")
        #expect(path.isSuperpath(of: path))
        #expect(path.isSubpath(of: path))
    }

    // MARK: Q6 — proper prefix

    @Test
    func q6_properPrefix() {
        let ck1: CasePath<Pixel, Color> = \Pixel.Cases.colored
        let ck2: CasePath<Color, Int> = \Color.Cases.red
        let innerPath = InductiveCasePath.Leaf<Color, Int>(casePath: ck2, name: "red")
        let branchPath = InductiveCasePath.Branch(casePath: ck1, name: "colored", tail: innerPath)
        let prefixPath = InductiveCasePath.Leaf<Pixel, Color>(casePath: ck1, name: "colored")
        #expect(prefixPath.isSuperpath(of: branchPath))
        #expect(branchPath.isSubpath(of: prefixPath))
    }

    // MARK: Q7 — value coherence

    @Test
    func q7_valueCoherence_leaf() {
        let ck: CasePath<Color, Int> = \Color.Cases.red
        let path = InductiveCasePath.Leaf<Color, Int>(casePath: ck, name: "red")
        let root = Color.red(99)
        #expect(path.preview(root) == root[case: ck])
    }

    @Test
    func q7_valueCoherence_branch() {
        let ck1: CasePath<Pixel, Color> = \Pixel.Cases.colored
        let ck2: CasePath<Color, Int> = \Color.Cases.red
        let innerPath = InductiveCasePath.Leaf<Color, Int>(casePath: ck2, name: "red")
        let branchPath = InductiveCasePath.Branch(casePath: ck1, name: "colored", tail: innerPath)
        let root = Pixel.colored(.red(77))
        let kleisli = root[case: ck1].flatMap { $0[case: ck2] }
        #expect(branchPath.preview(root) == kleisli)
    }

    @Test
    func q7_valueCoherence_nonMatchingCase_returnsNil() {
        let path = InductiveCasePath.Leaf<Color, Int>(casePath: \Color.Cases.red, name: "red")
        let root = Color.transparent
        #expect(path.preview(root) == nil)
    }

    // MARK: Q8 — leaf termination

    @Test
    func q8_leafTermination() {
        let path = InductiveCasePath.Leaf<Color, Int>(casePath: \Color.Cases.red, name: "red")
        #expect(path.componentKeyPaths.count == 1)
    }
}

// MARK: - Prism Laws

@Suite("InductiveCasePath prism laws")
struct InductiveCasePathPrismLawTests {
    // MARK: Prism Law 1 (preview ∘ review == id)

    @Test
    func law1_singleValueCase() {
        let path = Color.RedPath.value
        let value = 128
        #expect(path.preview(path.review(value)) == value)
    }

    @Test
    func law1_zeroValueCase() {
        let path = Color.TransparentPath.value
        let reviewed = path.review(())
        #expect(path.preview(reviewed) != nil)
    }

    // MARK: Prism Law 2 (review ∘ preview == id on matching case)

    @Test
    func law2_matchingCase() {
        let path = Color.RedPath.value
        let root = Color.red(200)
        if let value = path.preview(root) {
            #expect(path.review(value) == root)
        } else {
            Issue.record("Expected preview to succeed for Color.red(200)")
        }
    }

    @Test
    func law2_nonMatchingCase_previewNil() {
        let path = Color.RedPath.value
        let root = Color.transparent
        #expect(path.preview(root) == nil)
    }
}

// MARK: - GADT constructor tests (Phase 3 additions)

@Suite("InductiveCasePath GADT constructors")
struct InductiveCasePathGADTTests {
    @Test
    func leaf_componentKeyPaths() {
        let leaf = InductiveCasePath.Leaf<Color, Int>(casePath: \Color.Cases.red, name: "red")
        #expect(leaf.componentKeyPaths == ["red"])
    }

    @Test
    func leaf_preview_review_roundTrip() {
        let leaf = InductiveCasePath.Leaf<Color, Int>(casePath: \Color.Cases.red, name: "red")
        #expect(leaf.preview(leaf.review(42)) == 42)
    }

    @Test
    func branch_componentKeyPaths() {
        let inner = InductiveCasePath.Leaf<Color, Int>(casePath: \Color.Cases.red, name: "red")
        let branch = InductiveCasePath.Branch(casePath: \Pixel.Cases.colored, name: "colored", tail: inner)
        #expect(branch.componentKeyPaths == ["colored", "red"])
    }

    @Test
    func branch_preview_review_roundTrip() {
        let inner = InductiveCasePath.Leaf<Color, Int>(casePath: \Color.Cases.red, name: "red")
        let branch = InductiveCasePath.Branch(casePath: \Pixel.Cases.colored, name: "colored", tail: inner)
        let value = 99
        let root = branch.review(value)
        #expect(branch.preview(root) == value)
    }

    @Test
    func anyInductiveCasePath_erasureRoundTrip() {
        let leaf = InductiveCasePath.Leaf<Color, Int>(casePath: \Color.Cases.red, name: "red")
        let erased = AnyInductiveCasePath(leaf)
        #expect(erased.componentKeyPaths == ["red"])
        #expect(erased.preview(Color.red(7)) == 7)
        #expect(erased.review(7) == .red(7))
    }
}
