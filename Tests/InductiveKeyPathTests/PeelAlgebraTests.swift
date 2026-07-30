import Testing
@testable import InductiveKeyPath
@testable import TestFixtures

// MARK: - Peel primitive & Array-free structural path algebra tests

//
// Phase 2 (Plan `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk`) contract: the
// `@GADT`-emitted `_firstComponent`/`_dropFirstThen`/`_checkPrefix` peel drives an existential-free,
// demand-driven erased walk, and `isSuperpath`/`isSubpath` are computed structurally over it — no
// `[String]` (`componentKeyPaths`) array is materialised on the structural path. These tests exercise
// the peel on concrete `Leaf`/`Branch` values (not the `#inductive` existential) at 1/2/3 hops, so the
// walk is verified directly rather than through the array bridge.

@Suite("InductiveKeyPath peel primitive & structural path algebra")
struct PeelAlgebraTests {
    // Fixture paths (concrete, no existential):
    //   gp1 — \GrandParent.self               → identity, zero significant components
    //   b3  — \GrandParent.base3              → ["base3"]
    //   p1  — \GrandParent.parent1            → ["parent1"]
    //   b1  — \GrandParent.parent1.base1      → ["parent1", "base1"]
    //   i   — \GrandParent.parent1.base1.i    → ["parent1", "base1", "i"]

    private let gp1 = InductiveKeyPath.Leaf(step: \GrandParent.self, name: "self")
    private let b3 = InductiveKeyPath.Leaf(step: \GrandParent.base3, name: "base3")
    private let p1 = InductiveKeyPath.Leaf(step: \GrandParent.parent1, name: "parent1")
    private let b1 = InductiveKeyPath.Branch(
        step: \GrandParent.parent1, name: "parent1",
        tail: InductiveKeyPath.Leaf(step: \Parent1.base1, name: "base1")
    )
    private let i = InductiveKeyPath.Branch(
        step: \GrandParent.parent1, name: "parent1",
        tail: InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        )
    )

    // MARK: _firstComponent — the head name at each hop

    @Test
    func firstComponent_leaf_isItsName() {
        #expect(p1._firstComponent == "parent1")
        #expect(gp1._firstComponent == "self")
    }

    @Test
    func firstComponent_branch_isHeadName() {
        #expect(b1._firstComponent == "parent1")
        #expect(i._firstComponent == "parent1")
    }

    // MARK: _dropFirstThen — hands the concrete tail to a generic continuation

    @Test
    func dropFirstThen_leaf_isItsOwnTerminal() {
        // A leaf's DropFirst is itself; peeling re-hands the same single hop.
        let head = gp1._dropFirstThen { $0._firstComponent }
        #expect(head == "self")
    }

    @Test
    func dropFirstThen_branch_yieldsConcreteTailHead() {
        // Two-hop b1: dropping the head yields the concrete `base1` leaf tail — no `any`, no heap.
        let tailHead = b1._dropFirstThen { $0._firstComponent }
        #expect(tailHead == "base1")
    }

    @Test
    func dropFirstThen_branch_threeHop_peelsTwice() {
        // Peel twice through the concrete tails of the 3-hop path ["parent1", "base1", "i"]:
        // first drop → tail head "base1"; second drop → terminal leaf head "i".
        let firstTailHead = i._dropFirstThen { $0._firstComponent }
        let secondTailHead = i._dropFirstThen { first in
            first._dropFirstThen { $0._firstComponent }
        }
        #expect(firstTailHead == "base1")
        #expect(secondTailHead == "i")
    }

    // MARK: Structural superpath — reflexivity, prefix true, unrelated false (1/2/3-hop)

    @Test
    func superpath_reflexive() {
        #expect(gp1.isSuperpath(of: gp1))
        #expect(p1.isSuperpath(of: p1))
        #expect(b1.isSuperpath(of: b1))
        #expect(i.isSuperpath(of: i))
    }

    @Test
    func superpath_identity_isPrefixOfEverything() {
        #expect(gp1.isSuperpath(of: b3))
        #expect(gp1.isSuperpath(of: p1))
        #expect(gp1.isSuperpath(of: b1))
        #expect(gp1.isSuperpath(of: i))
    }

    @Test
    func superpath_properPrefix_true() {
        #expect(p1.isSuperpath(of: b1)) // 1-hop prefix of 2-hop
        #expect(p1.isSuperpath(of: i)) // 1-hop prefix of 3-hop
        #expect(b1.isSuperpath(of: i)) // 2-hop prefix of 3-hop
    }

    @Test
    func superpath_unrelated_false() {
        #expect(!p1.isSuperpath(of: b3)) // different first component
        #expect(!b3.isSuperpath(of: p1))
        #expect(!b1.isSuperpath(of: b3))
    }

    @Test
    func superpath_longerIsNotPrefixOfShorter_false() {
        #expect(!b1.isSuperpath(of: p1)) // 2-hop is not a prefix of 1-hop
        #expect(!i.isSuperpath(of: p1)) // 3-hop is not a prefix of 1-hop
        #expect(!i.isSuperpath(of: b1)) // 3-hop is not a prefix of 2-hop
    }

    // MARK: Structural subpath — the inverse relation

    @Test
    func subpath_isInverseOfSuperpath() {
        #expect(i.isSubpath(of: gp1))
        #expect(i.isSubpath(of: p1))
        #expect(i.isSubpath(of: b1))
        #expect(i.isSubpath(of: i)) // reflexive
        #expect(!p1.isSubpath(of: i)) // shorter is not a subpath of longer
    }

    // MARK: Partial-order properties over the structural walk

    @Test
    func antisymmetry() {
        #expect(p1.isSuperpath(of: b1))
        #expect(!b1.isSuperpath(of: p1))
    }

    @Test
    func transitivity() {
        #expect(gp1.isSuperpath(of: p1))
        #expect(p1.isSuperpath(of: i))
        #expect(gp1.isSuperpath(of: i)) // gp1 ⊒ p1 ⊒ i ⇒ gp1 ⊒ i
    }

    // MARK: Structural walk agrees with the `componentKeyPaths` array algebra

    //
    // The structural `_checkPrefix` computes exactly the `[String]`-prefix relation, but without
    // materialising the array: `isSuperpath` here runs entirely through `_dropFirstThen`, never
    // reading `componentKeyPaths`. This cross-check pins that equivalence on every fixture pair.

    @Test
    func structuralAgreesWithArrayAlgebra() {
        func arraySuperpath(
            _ lhs: some InductiveKeyPath.Induction,
            _ rhs: some InductiveKeyPath.Induction
        ) -> Bool {
            let mine = lhs.componentKeyPaths
            let theirs = rhs.componentKeyPaths
            guard mine.count <= theirs.count else { return false }
            return zip(mine, theirs).allSatisfy { $0 == $1 }
        }
        #expect(p1.isSuperpath(of: b1) == arraySuperpath(p1, b1))
        #expect(b1.isSuperpath(of: i) == arraySuperpath(b1, i))
        #expect(b3.isSuperpath(of: i) == arraySuperpath(b3, i))
        #expect(i.isSuperpath(of: p1) == arraySuperpath(i, p1))
        #expect(gp1.isSuperpath(of: i) == arraySuperpath(gp1, i))
    }
}
