import KeyPathAlgebra
import Testing
import TypeFamilies
@testable import InductiveKeyPath
@testable import TestFixtures

// MARK: - Non-copyable key path construction tests (Phase 3)

//
// Phase 3: the `borrowingMatches`/`isBorrowingSuperpath`/`isBorrowingSubpath` borrowing algebra
// and `>=~`/`<=~`/`>~`/`<~` operators are removed from `NonCopyableInductivePath` (they depended
// on `componentKeyPaths: [String]`, which required `name: StaticString`). Phase 4 will re-add
// borrowing comparison via `HopSequence.isPrefixOf`.
//
// This file verifies the Phase 3 non-copyable optic construction (Leaf/Branch with `hopID:`),
// `keyPath` composition, and `get` operations — the invariants that survive Phase 3.
//
// Fixture paths (matching PartialOrderTests for reference):
//   ncGP1 = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.self, hopID: SelfHop)
//   ncB3  = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.base3, hopID: GrandParent.Base3Hop)
//   ncP1  = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.parent1, hopID: GrandParent.Parent1Hop)
//   ncB1  = NonCopyableInductiveKeyPath.Branch(step: \GrandParent.parent1, hopID: GrandParent.Parent1Hop,
//             tail: NonCopyableInductiveKeyPath.Leaf(step: \Parent1.base1, hopID: Parent1.Base1Hop))

@Suite("NonCopyable key path construction (Phase 3)")
struct NonCopyableBorrowingAlgebraTests {
    // MARK: Construction and keyPath correctness

    @Test
    func leaf_keyPath_isStoredStep() {
        let ncGP1 = NonCopyableInductiveKeyPath.Leaf(
            step: \GrandParent.self, hopID: PathHopID(SelfHop.self)
        )
        #expect(ncGP1.keyPath == \GrandParent.self)
    }

    @Test
    func leaf_keyPath_differentSteps() {
        let ncB3 = NonCopyableInductiveKeyPath.Leaf(
            step: \GrandParent.base3, hopID: PathHopID(GrandParent.Base3Hop.self)
        )
        #expect(ncB3.keyPath == \GrandParent.base3)
    }

    @Test
    func branch_keyPath_isComposed() {
        let ncB1 = NonCopyableInductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: NonCopyableInductiveKeyPath.Leaf(
                step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self)
            )
        )
        let expected = (\GrandParent.parent1).appending(path: \Parent1.base1)
        #expect(ncB1.keyPath == expected)
    }

    // MARK: get operations

    @Test
    func leaf_get_readsCorrectly() {
        let ncP1 = NonCopyableInductiveKeyPath.Leaf(
            step: \GrandParent.i, hopID: PathHopID(GrandParent.IHop.self)
        )
        let gp = GrandParent()
        let value = ncP1.get(gp)
        #expect(value == gp.i)
    }

    @Test
    func branch_get_readsComposedValue() {
        let ncB1 = NonCopyableInductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: NonCopyableInductiveKeyPath.Leaf(
                step: \Parent1.i, hopID: PathHopID(Parent1.IHop.self)
            )
        )
        let gp = GrandParent()
        let value = ncB1.get(gp)
        #expect(value == gp.parent1.i)
    }

    // MARK: Copyable family keyPath agreement

    @Test
    func leaf_keyPath_matchesCopyableFamily() {
        let ncGP1 = NonCopyableInductiveKeyPath.Leaf(
            step: \GrandParent.self, hopID: PathHopID(SelfHop.self)
        )
        let copyable = InductiveKeyPath.Leaf(
            step: \GrandParent.self, hopID: PathHopID(SelfHop.self)
        )
        #expect(ncGP1.keyPath == copyable.keyPath)
    }

    @Test
    func leaf_keyPath_base3_matchesCopyableFamily() {
        let ncB3 = NonCopyableInductiveKeyPath.Leaf(
            step: \GrandParent.base3, hopID: PathHopID(GrandParent.Base3Hop.self)
        )
        let copyable = InductiveKeyPath.Leaf(
            step: \GrandParent.base3, hopID: PathHopID(GrandParent.Base3Hop.self)
        )
        #expect(ncB3.keyPath == copyable.keyPath)
    }

    @Test
    func branch_keyPath_matchesCopyableFamily() {
        let ncB1 = NonCopyableInductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: NonCopyableInductiveKeyPath.Leaf(
                step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self)
            )
        )
        let copyable = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: InductiveKeyPath.Leaf(
                step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self)
            )
        )
        #expect(ncB1.keyPath == copyable.keyPath)
    }

    // MARK: NonCopyableInductivePath marker conformance

    @Test
    func leaf_conformsToNonCopyableInductivePath() {
        /// Verifies the conformance declaration is in place (compile-time check via generic).
        /// `NonCopyableInductiveKeyPath.Leaf` is `~Copyable`, so `T` must suppress the Copyable req.
        func acceptsMarker(_: borrowing some NonCopyableInductivePath & ~Copyable) -> Bool {
            true
        }
        let ncGP1 = NonCopyableInductiveKeyPath.Leaf(
            step: \GrandParent.self, hopID: PathHopID(SelfHop.self)
        )
        let result = acceptsMarker(ncGP1)
        #expect(result)
    }
}
