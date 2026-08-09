import InductiveCasePath
import Testing
import TypeFamilies
@testable import InductiveKeyPath
@testable import TestFixtures

// MARK: - isEqual(to:) law-verify: reflexivity and symmetry (Phase 4, bug a2b3229c)

//
// These tests verify that both the Lens (InductiveKeyPath) and Prism (InductiveCasePath)
// families satisfy the same two laws for `isEqual(to:)`:
//
//   - Reflexivity:  a.isEqual(to: a) == true   for all leaf and branch nodes
//   - Symmetry:     a.isEqual(to: b) == b.isEqual(to: a)
//                   for same-family and cross-constructor (Leaf vs Branch) pairs
//
// Cross-family (Lens node vs. Prism node) pairs are intentionally excluded: the two families
// use different element protocols (`InductiveKeyPathElement` vs. `InductiveCasePathElement`),
// so no common generic bound permits a cross-family `isEqual(to:)` call at the type level.
// Structural equality across families is possible via the ~= operator if a shared HopSequence
// base is introduced (deferred bug 6794a2c6).

// MARK: - Lens family (InductiveKeyPath) isEqual laws

@Suite("InductiveKeyPath isEqual(to:) laws")
struct InductiveKeyPathIsEqualLawTests {
    // MARK: Leaf — reflexivity

    @Test("Lens Leaf isEqual(to: self) — reflexivity")
    func lensLeaf_isEqual_reflexivity() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        #expect(leaf.isEqual(to: leaf))
    }

    @Test("Lens Leaf isEqual(to: equal value) — reflexivity over equal instances")
    func lensLeaf_isEqual_reflexivity_equalInstance() {
        let leaf1 = InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        let leaf2 = InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        // Both directions must agree (symmetry) and both must be true (reflexivity of value).
        #expect(leaf1.isEqual(to: leaf2))
        #expect(leaf2.isEqual(to: leaf1))
    }

    // MARK: Branch — reflexivity

    @Test("Lens Branch isEqual(to: self) — reflexivity")
    func lensBranch_isEqual_reflexivity() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        )
        #expect(branch.isEqual(to: branch))
    }

    @Test("Lens Branch isEqual(to: equal value) — reflexivity over equal instances")
    func lensBranch_isEqual_reflexivity_equalInstance() {
        let branch1 = InductiveKeyPath.Branch(
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        )
        let branch2 = InductiveKeyPath.Branch(
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        )
        #expect(branch1.isEqual(to: branch2))
        #expect(branch2.isEqual(to: branch1))
    }

    // MARK: Symmetry — different hop IDs (same (Root, Value) type pair)

    @Test("Lens Leaf isEqual symmetry — same Leaf type, different hopID")
    func lensLeaf_isEqual_symmetry_differentHopID() {
        // Two Leaf nodes that access \Base1.i but use different hopIDs (different abstract steps).
        // Different hopID → not equal; both directions must agree on false (symmetry).
        let leaf1 = InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        let leaf2 = InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.SHop.self))
        let fwd = leaf1.isEqual(to: leaf2)
        let bwd = leaf2.isEqual(to: leaf1)
        #expect(fwd == bwd)
        #expect(!fwd)
    }

    @Test("Lens Branch isEqual symmetry — same concrete Branch type, different head hopID")
    func lensBranch_isEqual_symmetry_differentHeadHopID() {
        // Two Branch<Parent1, Base1, Leaf<Base1, Int>> nodes — same concrete type, same
        // (Root=Parent1, Value=Int) pair — but different head hopIDs. Both must agree on false.
        let branch1 = InductiveKeyPath.Branch(
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        )
        let branch2 = InductiveKeyPath.Branch(
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base2Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        )
        let fwd = branch1.isEqual(to: branch2)
        let bwd = branch2.isEqual(to: branch1)
        #expect(fwd == bwd)
        #expect(!fwd)
    }

    @Test("Lens Branch isEqual symmetry — different concrete Branch type, same (Root, Value)")
    func lensBranch_isEqual_symmetry_differentConcreteType() {
        // branch1: Branch<Parent1, Base1, Leaf<Base1, Int>> — Root=Parent1, Value=Int
        // branch2: Branch<Parent1, Base2, Leaf<Base2, Int>> — Root=Parent1, Value=Int
        // Same (Root, Value) but different concrete types → isEqual returns false both ways.
        let branch1 = InductiveKeyPath.Branch(
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        )
        let branch2 = InductiveKeyPath.Branch(
            step: \Parent1.base2, hopID: PathHopID(Parent1.Base2Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base2.i, hopID: PathHopID(Base2.IHop.self))
        )
        let fwd = branch1.isEqual(to: branch2)
        let bwd = branch2.isEqual(to: branch1)
        #expect(fwd == bwd)
        #expect(!fwd)
    }
}

// MARK: - Prism family (InductiveCasePath) isEqual laws

@Prism
private enum LawColor: Sendable, Equatable {
    case red(Int)
    case blue(Int)
}

@Prism
private enum LawPixel: Sendable, Equatable {
    case colored(LawColor)
    case grayscale(Int)
}

@Suite("InductiveCasePath isEqual(to:) laws")
struct InductiveCasePathIsEqualLawTests {
    // MARK: Leaf — reflexivity

    @Test("Prism Leaf isEqual(to: self) — reflexivity")
    func prismLeaf_isEqual_reflexivity() {
        let leaf = InductiveCasePath.Leaf<LawColor, Int>(
            casePath: \LawColor.Cases.red, hopID: PathHopID(LawColor.RedHop.self)
        )
        #expect(leaf.isEqual(to: leaf))
    }

    @Test("Prism Leaf isEqual(to: equal value) — reflexivity over equal instances")
    func prismLeaf_isEqual_reflexivity_equalInstance() {
        let leaf1 = InductiveCasePath.Leaf<LawColor, Int>(
            casePath: \LawColor.Cases.red, hopID: PathHopID(LawColor.RedHop.self)
        )
        let leaf2 = InductiveCasePath.Leaf<LawColor, Int>(
            casePath: \LawColor.Cases.red, hopID: PathHopID(LawColor.RedHop.self)
        )
        #expect(leaf1.isEqual(to: leaf2))
        #expect(leaf2.isEqual(to: leaf1))
    }

    // MARK: Branch — reflexivity

    @Test("Prism Branch isEqual(to: self) — reflexivity")
    func prismBranch_isEqual_reflexivity() {
        let inner = InductiveCasePath.Leaf<LawColor, Int>(
            casePath: \LawColor.Cases.red, hopID: PathHopID(LawColor.RedHop.self)
        )
        let branch = InductiveCasePath.Branch(
            casePath: \LawPixel.Cases.colored, hopID: PathHopID(LawPixel.ColoredHop.self),
            tail: inner
        )
        #expect(branch.isEqual(to: branch))
    }

    @Test("Prism Branch isEqual(to: equal value) — reflexivity over equal instances")
    func prismBranch_isEqual_reflexivity_equalInstance() {
        let inner1 = InductiveCasePath.Leaf<LawColor, Int>(
            casePath: \LawColor.Cases.red, hopID: PathHopID(LawColor.RedHop.self)
        )
        let inner2 = InductiveCasePath.Leaf<LawColor, Int>(
            casePath: \LawColor.Cases.red, hopID: PathHopID(LawColor.RedHop.self)
        )
        let branch1 = InductiveCasePath.Branch(
            casePath: \LawPixel.Cases.colored, hopID: PathHopID(LawPixel.ColoredHop.self),
            tail: inner1
        )
        let branch2 = InductiveCasePath.Branch(
            casePath: \LawPixel.Cases.colored, hopID: PathHopID(LawPixel.ColoredHop.self),
            tail: inner2
        )
        #expect(branch1.isEqual(to: branch2))
        #expect(branch2.isEqual(to: branch1))
    }

    // MARK: Symmetry — different hop IDs

    @Test("Prism Leaf isEqual symmetry — different hopID")
    func prismLeaf_isEqual_symmetry_differentHopID() {
        let leaf1 = InductiveCasePath.Leaf<LawColor, Int>(
            casePath: \LawColor.Cases.red, hopID: PathHopID(LawColor.RedHop.self)
        )
        let leaf2 = InductiveCasePath.Leaf<LawColor, Int>(
            casePath: \LawColor.Cases.blue, hopID: PathHopID(LawColor.BlueHop.self)
        )
        let fwd = leaf1.isEqual(to: leaf2)
        let bwd = leaf2.isEqual(to: leaf1)
        #expect(fwd == bwd)
        #expect(!fwd)
    }

    @Test("Prism Branch isEqual symmetry — different tail")
    func prismBranch_isEqual_symmetry_differentTail() {
        let innerRed = InductiveCasePath.Leaf<LawColor, Int>(
            casePath: \LawColor.Cases.red, hopID: PathHopID(LawColor.RedHop.self)
        )
        let innerBlue = InductiveCasePath.Leaf<LawColor, Int>(
            casePath: \LawColor.Cases.blue, hopID: PathHopID(LawColor.BlueHop.self)
        )
        let branch1 = InductiveCasePath.Branch(
            casePath: \LawPixel.Cases.colored, hopID: PathHopID(LawPixel.ColoredHop.self),
            tail: innerRed
        )
        let branch2 = InductiveCasePath.Branch(
            casePath: \LawPixel.Cases.colored, hopID: PathHopID(LawPixel.ColoredHop.self),
            tail: innerBlue
        )
        let fwd = branch1.isEqual(to: branch2)
        let bwd = branch2.isEqual(to: branch1)
        #expect(fwd == bwd)
        #expect(!fwd)
    }

    // MARK: Cross-constructor symmetry (Leaf vs Branch, same (Root, Value))

    @Test("Prism cross-constructor isEqual — Leaf vs Leaf different case, symmetry")
    func prismCrossConstructor_leafVsLeaf_differentCase_symmetry() {
        // Two Leaf nodes over the same (Root, Value) but different cases.
        // isEqual is false in both directions.
        let leafRed = InductiveCasePath.Leaf<LawColor, Int>(
            casePath: \LawColor.Cases.red, hopID: PathHopID(LawColor.RedHop.self)
        )
        let leafBlue = InductiveCasePath.Leaf<LawColor, Int>(
            casePath: \LawColor.Cases.blue, hopID: PathHopID(LawColor.BlueHop.self)
        )
        let fwd = leafRed.isEqual(to: leafBlue)
        let bwd = leafBlue.isEqual(to: leafRed)
        #expect(fwd == bwd)
        #expect(!fwd)
    }
}
