import KeyPathAlgebra
import Testing
@testable import InductiveKeyPath

// swiftformat:disable redundantSelf
@testable import TestFixtures

// MARK: - Extensional equality (~=) and partial order (>=~, <=~, >~, <~)

//
// #inductive returns AnyInductiveKeyPath<Root, Value>, which uses extensional equality:
// two paths are equal iff they share the same cut-eliminated component sequence.
//
// Four paths from GrandParent to Int representing the same morphism
// (["parent1", "base1", "i"]) after cut-eliminating identity (\.self) hops:
//
//   path1 — no identity hops
//   path2 — identity hops in middle
//   path3 — leading identity hop
//   path4 — identity hops throughout
//
// All four share componentKeyPaths == ["parent1", "base1", "i"].
//
// AnyInductiveKeyPath equality (==): extensional — all four compare equal.
// Extensional equality (~=):         same — all four are mutually ~=.
// Hash:                               aligned with == — all four produce the same hashValue.
// Extensional order (>=~ etc):        same cut-eliminated prefix logic.

@Suite("InductiveKeyPath extensional equality (~=) and partial order (>=~, <=~, >~, <~)")
struct ExtensionalMatchTests {
    // MARK: - componentKeyPaths cut-elimination

    @Test
    func identityMiddle_componentKeyPaths_cutEliminated() {
        let path2 = #inductive(\GrandParent.parent1.self.base1.self.i)
        #expect(path2.componentKeyPaths == ["parent1", "base1", "i"])
    }

    @Test
    func identityFirst_componentKeyPaths_cutEliminated() {
        let path3 = #inductive(\GrandParent.self.parent1.base1.i)
        #expect(path3.componentKeyPaths == ["parent1", "base1", "i"])
    }

    @Test
    func identityThroughout_componentKeyPaths_cutEliminated() {
        let path4 = #inductive(\GrandParent.self.parent1.self.base1.self.i)
        #expect(path4.componentKeyPaths == ["parent1", "base1", "i"])
    }

    // MARK: - AnyInductiveKeyPath equality (==): extensional

    @Test
    func noIdentity_identityMiddle_equal() {
        let path1 = #inductive(\GrandParent.parent1.base1.i)
        let path2 = #inductive(\GrandParent.parent1.self.base1.self.i)
        #expect(path1 == path2)
    }

    @Test
    func leadingIdentity_equal() {
        let path3 = #inductive(\GrandParent.self.parent1.base1.i)
        let path4 = #inductive(\GrandParent.self.parent1.self.base1.self.i)
        #expect(path3 == path4)
    }

    // MARK: - Extensional equality (~=): same component sequence

    @Test
    func sameType_identityMiddle_extensionallyEqual() {
        let path1 = #inductive(\GrandParent.parent1.base1.i)
        let path2 = #inductive(\GrandParent.parent1.self.base1.self.i)
        #expect(path1 ~= path2)
        #expect(path2 ~= path1)
    }

    @Test
    func crossType_identityFirst_extensionallyEqual() {
        let leaf1 = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, name: "parent1",
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, name: "base1",
                tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
            )
        )
        let leaf3 = InductiveKeyPath.Branch(
            step: \GrandParent.self, name: "self",
            tail: InductiveKeyPath.Branch(
                step: \GrandParent.parent1, name: "parent1",
                tail: InductiveKeyPath.Branch(
                    step: \Parent1.base1, name: "base1",
                    tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
                )
            )
        )
        #expect(leaf1 ~= leaf3)
        #expect(leaf3 ~= leaf1)
    }

    @Test
    func allFour_mutuallyExtensionallyEqual() {
        let path1 = #inductive(\GrandParent.parent1.base1.i)
        let path2 = #inductive(\GrandParent.parent1.self.base1.self.i)
        let path3 = #inductive(\GrandParent.self.parent1.base1.i)
        let path4 = #inductive(\GrandParent.self.parent1.self.base1.self.i)

        #expect(path1 ~= path2)
        #expect(path1 ~= path3)
        #expect(path1 ~= path4)
        #expect(path2 ~= path3)
        #expect(path2 ~= path4)
        #expect(path3 ~= path4)
    }

    @Test
    func differentComponentSequence_doesNotExtensionallyMatch() {
        let viaBase1 = #inductive(\GrandParent.parent1.base1.i)
        let viaBase2 = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, name: "parent1",
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base2, name: "base2",
                tail: InductiveKeyPath.Leaf(step: \Base2.i, name: "i")
            )
        )
        #expect(!(viaBase1 ~= viaBase2))
        #expect(!(viaBase2 ~= viaBase1))
    }

    // MARK: - Hash alignment with ~=

    @Test
    func identityMiddle_sameHash() {
        let path1 = #inductive(\GrandParent.parent1.base1.i)
        let path2 = #inductive(\GrandParent.parent1.self.base1.self.i)
        #expect(path1.hashValue == path2.hashValue)
    }

    @Test
    func allFour_sameHash() {
        let path1 = #inductive(\GrandParent.parent1.base1.i)
        let path2 = #inductive(\GrandParent.parent1.self.base1.self.i)
        let path3 = #inductive(\GrandParent.self.parent1.base1.i)
        let path4 = #inductive(\GrandParent.self.parent1.self.base1.self.i)

        #expect(path1.hashValue == path2.hashValue)
        #expect(path1.hashValue == path3.hashValue)
        #expect(path1.hashValue == path4.hashValue)
    }

    // MARK: - Extensional partial order (>=~, <=~, >~, <~)

    @Test
    func extensionalSuperpath_reflexivity() {
        let path1 = #inductive(\GrandParent.parent1.base1.i)
        let path2 = #inductive(\GrandParent.parent1.self.base1.self.i)
        #expect(path1 >=~ path2)
        #expect(path2 >=~ path1)
        #expect(!(path1 >~ path2))
        #expect(!(path2 >~ path1))
    }

    @Test
    func extensionalSuperpath_prefixOrder() {
        let gp1 = #inductive(\GrandParent.self)
        let p1 = #inductive(\GrandParent.parent1)
        let b1 = #inductive(\GrandParent.parent1.base1)
        let i_id = #inductive(\GrandParent.self.parent1.base1.i)

        #expect(gp1 >=~ p1)
        #expect(gp1 >=~ b1)
        #expect(gp1 >=~ i_id)
        #expect(gp1 >~ p1)
        #expect(gp1 >~ i_id)

        #expect(p1 >=~ b1)
        #expect(p1 >=~ i_id)
        #expect(p1 >~ i_id)
        #expect(!(p1 >=~ gp1))

        #expect(b1 >=~ i_id)
        #expect(!(b1 >=~ p1))
        #expect(!(b1 >=~ gp1))

        #expect(i_id <=~ gp1)
        #expect(i_id <=~ p1)
        #expect(i_id <=~ b1)
        #expect(i_id <~ gp1)
        #expect(i_id <~ p1)
        #expect(i_id <~ b1)
        #expect(!(i_id <~ i_id))
    }

    @Test
    func extensionalOrder_identityHopsDoNotAffectOrder() {
        let p1_clean = #inductive(\GrandParent.parent1)
        let p1_id = #inductive(\GrandParent.self.parent1)
        let i_clean = #inductive(\GrandParent.parent1.base1.i)
        let i_id = #inductive(\GrandParent.self.parent1.base1.i)

        #expect(p1_clean >=~ p1_id)
        #expect(p1_id >=~ p1_clean)
        #expect(!(p1_clean >~ p1_id))

        #expect(p1_clean >=~ i_clean)
        #expect(p1_clean >=~ i_id)
        #expect(p1_id >=~ i_clean)
        #expect(p1_id >=~ i_id)

        #expect(p1_clean >~ i_clean)
        #expect(p1_id >~ i_id)
        #expect(p1_clean >~ i_id)
        #expect(p1_id >~ i_clean)
    }
}
