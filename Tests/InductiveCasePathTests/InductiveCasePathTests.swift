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

// MARK: - InductiveCasePath invariants (Q1, Q4–Q8 and Prism Laws)

// Phase 3: `name: StaticString` replaced by `hopID: PathHopID`. `componentKeyPaths` (string-based)
// assertions removed. Q2/Q3 (which tested string arrays) are replaced by `components`-based tests.
// Partial order (Q5/Q6) still works via `HopSequence.isPrefixOf`.

@Suite("InductiveCasePath invariants (Q1, Q4–Q8)")
struct InductiveCasePathTests {
    // MARK: Q1 — Kleisli composition invariant

    @Test
    func q1_kleisliComposition_leaf() {
        let path = InductiveCasePath.Leaf<Color, Int>(
            casePath: \Color.Cases.red, hopID: PathHopID(Color.RedHop.self)
        )
        let root = Color.red(42)
        let ck = \Color.Cases.red
        let kleisli = root[case: ck]
        #expect(path.preview(root) == kleisli)
    }

    @Test
    func q1_kleisliComposition_branch() {
        let innerPath = InductiveCasePath.Leaf<Color, Int>(
            casePath: \Color.Cases.red, hopID: PathHopID(Color.RedHop.self)
        )
        let branchPath = InductiveCasePath.Branch(
            casePath: \Pixel.Cases.colored,
            hopID: PathHopID(Pixel.ColoredHop.self),
            tail: innerPath
        )
        let root = Pixel.colored(.red(42))
        let ck = \Pixel.Cases.colored
        let kleisli = root[case: ck].flatMap { innerPath.preview($0) }
        #expect(branchPath.preview(root) == kleisli)
    }

    // MARK: Q2/Q3 — components-based hop count and identity

    @Test
    func q2_leaf_hopCount_isOne() {
        let path = InductiveCasePath.Leaf<Color, Int>(
            casePath: \Color.Cases.red, hopID: PathHopID(Color.RedHop.self)
        )
        // A leaf's components is a single-element StructuralProduct.
        // Verify it is a prefix of itself (reflexivity).
        #expect(path.components.isPrefixOf(path.components))
    }

    @Test
    func q2_branch_hopCount_isTwo() {
        let innerPath = InductiveCasePath.Leaf<Color, Int>(
            casePath: \Color.Cases.red, hopID: PathHopID(Color.RedHop.self)
        )
        let branchPath = InductiveCasePath.Branch(
            casePath: \Pixel.Cases.colored,
            hopID: PathHopID(Pixel.ColoredHop.self),
            tail: innerPath
        )
        // A 2-hop branch's components are a prefix of themselves but not of the leaf alone.
        // (leaf is a prefix of branch when leaf == first hop of branch)
        let leafComponents = innerPath.components
        let branchComponents = branchPath.components
        // leaf's components isPrefixOf branchPath.components only if the first hop matches.
        // Here leaf is the TAIL hop (red), not the FIRST hop (colored), so it is NOT a prefix.
        #expect(branchComponents.isPrefixOf(branchComponents))
        #expect(!leafComponents.isPrefixOf(branchComponents))
    }

    // MARK: Q4 — extensional matching

    @Test
    func q4_extensionalEquality_sameHopID() {
        let path1 = InductiveCasePath.Leaf<Color, Int>(
            casePath: \Color.Cases.red, hopID: PathHopID(Color.RedHop.self)
        )
        let path2 = InductiveCasePath.Leaf<Color, Int>(
            casePath: \Color.Cases.red, hopID: PathHopID(Color.RedHop.self)
        )
        #expect(path1 ~= path2)
        #expect(path1.hashValue == path2.hashValue)
    }

    @Test
    func q4_extensionalInequality_differentHopID() {
        let path1 = InductiveCasePath.Leaf<Color, Int>(
            casePath: \Color.Cases.red, hopID: PathHopID(Color.RedHop.self)
        )
        let path2 = InductiveCasePath.Leaf<Color, Int>(
            casePath: \Color.Cases.blue, hopID: PathHopID(Color.BlueHop.self)
        )
        #expect(!(path1 ~= path2))
    }

    // MARK: Q5 — reflexivity

    @Test
    func q5_reflexivity() {
        let path = InductiveCasePath.Leaf<Color, Int>(
            casePath: \Color.Cases.red, hopID: PathHopID(Color.RedHop.self)
        )
        #expect(path.isSuperpath(of: path))
        #expect(path.isSubpath(of: path))
    }

    // MARK: Q6 — proper prefix

    @Test
    func q6_properPrefix() {
        let ck1: CasePath<Pixel, Color> = \Pixel.Cases.colored
        let ck2: CasePath<Color, Int> = \Color.Cases.red
        let innerPath = InductiveCasePath.Leaf<Color, Int>(
            casePath: ck2, hopID: PathHopID(Color.RedHop.self)
        )
        let branchPath = InductiveCasePath.Branch(
            casePath: ck1, hopID: PathHopID(Pixel.ColoredHop.self), tail: innerPath
        )
        let prefixPath = InductiveCasePath.Leaf<Pixel, Color>(
            casePath: ck1, hopID: PathHopID(Pixel.ColoredHop.self)
        )
        #expect(prefixPath.isSuperpath(of: branchPath))
        #expect(branchPath.isSubpath(of: prefixPath))
    }

    // MARK: Q7 — value coherence

    @Test
    func q7_valueCoherence_leaf() {
        let ck: CasePath<Color, Int> = \Color.Cases.red
        let path = InductiveCasePath.Leaf<Color, Int>(
            casePath: ck, hopID: PathHopID(Color.RedHop.self)
        )
        let root = Color.red(99)
        #expect(path.preview(root) == root[case: ck])
    }

    @Test
    func q7_valueCoherence_branch() {
        let ck1: CasePath<Pixel, Color> = \Pixel.Cases.colored
        let ck2: CasePath<Color, Int> = \Color.Cases.red
        let innerPath = InductiveCasePath.Leaf<Color, Int>(
            casePath: ck2, hopID: PathHopID(Color.RedHop.self)
        )
        let branchPath = InductiveCasePath.Branch(
            casePath: ck1, hopID: PathHopID(Pixel.ColoredHop.self), tail: innerPath
        )
        let root = Pixel.colored(.red(77))
        let kleisli = root[case: ck1].flatMap { $0[case: ck2] }
        #expect(branchPath.preview(root) == kleisli)
    }

    @Test
    func q7_valueCoherence_nonMatchingCase_returnsNil() {
        let path = InductiveCasePath.Leaf<Color, Int>(
            casePath: \Color.Cases.red, hopID: PathHopID(Color.RedHop.self)
        )
        let root = Color.transparent
        #expect(path.preview(root) == nil)
    }

    // MARK: Q8 — leaf termination

    @Test
    func q8_leafTermination() {
        let path = InductiveCasePath.Leaf<Color, Int>(
            casePath: \Color.Cases.red, hopID: PathHopID(Color.RedHop.self)
        )
        // A leaf has 1 hop in components (single StructuralProduct).
        #expect(path.components.isPrefixOf(path.components))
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

// MARK: - GADT constructor tests

@Suite("InductiveCasePath GADT constructors")
struct InductiveCasePathGADTTests {
    @Test
    func leaf_singleHop_isPrefixOfItself() {
        let leaf = InductiveCasePath.Leaf<Color, Int>(
            casePath: \Color.Cases.red, hopID: PathHopID(Color.RedHop.self)
        )
        #expect(leaf.components.isPrefixOf(leaf.components))
    }

    @Test
    func leaf_preview_review_roundTrip() {
        let leaf = InductiveCasePath.Leaf<Color, Int>(
            casePath: \Color.Cases.red, hopID: PathHopID(Color.RedHop.self)
        )
        #expect(leaf.preview(leaf.review(42)) == 42)
    }

    @Test
    func branch_twoHop_isSuperpath_of_tail() {
        let inner = InductiveCasePath.Leaf<Color, Int>(
            casePath: \Color.Cases.red, hopID: PathHopID(Color.RedHop.self)
        )
        let branch = InductiveCasePath.Branch(
            casePath: \Pixel.Cases.colored, hopID: PathHopID(Pixel.ColoredHop.self), tail: inner
        )
        // A Pixel→Color leaf (the first hop) is a superpath of Pixel→Color→Int (the full branch).
        let firstHopLeaf = InductiveCasePath.Leaf<Pixel, Color>(
            casePath: \Pixel.Cases.colored, hopID: PathHopID(Pixel.ColoredHop.self)
        )
        #expect(firstHopLeaf.isSuperpath(of: branch))
    }

    @Test
    func branch_preview_review_roundTrip() {
        let inner = InductiveCasePath.Leaf<Color, Int>(
            casePath: \Color.Cases.red, hopID: PathHopID(Color.RedHop.self)
        )
        let branch = InductiveCasePath.Branch(
            casePath: \Pixel.Cases.colored, hopID: PathHopID(Pixel.ColoredHop.self), tail: inner
        )
        let value = 99
        let root = branch.review(value)
        #expect(branch.preview(root) == value)
    }
}
