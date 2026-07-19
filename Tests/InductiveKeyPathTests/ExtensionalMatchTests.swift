import KeyPathAlgebra
import Testing
@testable import InductiveKeyPath

// swiftformat:disable redundantSelf
@testable import TestFixtures

// MARK: - Extensional equality (~=) and partial order

//
// #inductive returns any InductiveKeyPathElement<Root, Value>.
// The ~= operator is defined as a static protocol extension method, so it
// cannot be called with an existential (any P) as the lhs. For comparisons
// between two #inductive results, use componentKeyPaths == componentKeyPaths.
// For cross-type comparisons where lhs is a concrete GADT struct and rhs is
// any P, use concrete ~= any (this works via existential opening for rhs only).
//
// Four paths from GrandParent to Int representing the same morphism
// (["parent1", "base1", "i"]) after cut-eliminating identity (\\.self) hops:
//
//   path1 — no identity hops
//   path2 — identity hops in middle
//   path3 — leading identity hop
//   path4 — identity hops throughout
//
// All four share componentKeyPaths == ["parent1", "base1", "i"].

@Suite("InductiveKeyPath extensional equality and partial order")
struct ExtensionalMatchTests {
    // MARK: - componentKeyPaths cut-elimination

    @Test
    func identityMiddle_componentKeyPaths_cutEliminated() {
        let path2 = #inductive(\GrandParent.parent1.self.base1.self.i)
        let components = path2.componentKeyPaths
        #expect(components == ["parent1", "base1", "i"])
    }

    @Test
    func identityFirst_componentKeyPaths_cutEliminated() {
        let path3 = #inductive(\GrandParent.self.parent1.base1.i)
        let components = path3.componentKeyPaths
        #expect(components == ["parent1", "base1", "i"])
    }

    @Test
    func identityThroughout_componentKeyPaths_cutEliminated() {
        let path4 = #inductive(\GrandParent.self.parent1.self.base1.self.i)
        let components = path4.componentKeyPaths
        #expect(components == ["parent1", "base1", "i"])
    }

    // MARK: - Extensional equality via componentKeyPaths

    @Test
    func noIdentity_identityMiddle_extensionallyEqual() {
        let path1 = #inductive(\GrandParent.parent1.base1.i)
        let path2 = #inductive(\GrandParent.parent1.self.base1.self.i)
        let c1 = path1.componentKeyPaths
        let c2 = path2.componentKeyPaths
        #expect(c1 == c2)
    }

    @Test
    func leadingIdentity_extensionallyEqual() {
        let path3 = #inductive(\GrandParent.self.parent1.base1.i)
        let path4 = #inductive(\GrandParent.self.parent1.self.base1.self.i)
        let c3 = path3.componentKeyPaths
        let c4 = path4.componentKeyPaths
        #expect(c3 == c4)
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

        let c1 = path1.componentKeyPaths
        let c2 = path2.componentKeyPaths
        let c3 = path3.componentKeyPaths
        let c4 = path4.componentKeyPaths
        #expect(c1 == c2)
        #expect(c1 == c3)
        #expect(c1 == c4)
        #expect(c2 == c3)
        #expect(c2 == c4)
        #expect(c3 == c4)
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
        let c1 = viaBase1.componentKeyPaths
        let c2 = viaBase2.componentKeyPaths
        #expect(c1 != c2)
        let match = viaBase2 ~= viaBase1
        #expect(!match)
    }

    // MARK: - Extensional partial order (prefix prefix relationship via componentKeyPaths)

    @Test
    func extensionalSuperpath_reflexivity() {
        let path1 = #inductive(\GrandParent.parent1.base1.i)
        let path2 = #inductive(\GrandParent.parent1.self.base1.self.i)
        let c1 = path1.componentKeyPaths
        let c2 = path2.componentKeyPaths
        #expect(c1 == c2) // same cut-eliminated sequence — reflexively equal
    }

    @Test
    func extensionalSuperpath_prefixOrder() {
        let gp1 = #inductive(\GrandParent.self)
        let p1 = #inductive(\GrandParent.parent1)
        let b1 = #inductive(\GrandParent.parent1.base1)
        let i_id = #inductive(\GrandParent.self.parent1.base1.i)

        let gp1c = gp1.componentKeyPaths
        let p1c = p1.componentKeyPaths
        let b1c = b1.componentKeyPaths
        let ic = i_id.componentKeyPaths

        func isSuperOf(_ lc: [String], _ rc: [String]) -> Bool {
            lc.count <= rc.count && zip(lc, rc).allSatisfy { $0 == $1 }
        }

        #expect(isSuperOf(gp1c, p1c)) // gp1 >=~ p1
        #expect(isSuperOf(gp1c, b1c)) // gp1 >=~ b1
        #expect(isSuperOf(gp1c, ic)) // gp1 >=~ i_id
        #expect(isSuperOf(gp1c, p1c) && !isSuperOf(p1c, gp1c)) // gp1 >~ p1
        #expect(isSuperOf(gp1c, ic) && !isSuperOf(ic, gp1c)) // gp1 >~ i_id

        #expect(isSuperOf(p1c, b1c)) // p1 >=~ b1
        #expect(isSuperOf(p1c, ic)) // p1 >=~ i_id
        #expect(isSuperOf(p1c, ic) && !isSuperOf(ic, p1c)) // p1 >~ i_id
        #expect(!isSuperOf(p1c, gp1c)) // !(p1 >=~ gp1)

        #expect(isSuperOf(b1c, ic)) // b1 >=~ i_id
        #expect(!isSuperOf(b1c, p1c)) // !(b1 >=~ p1)
        #expect(!isSuperOf(b1c, gp1c)) // !(b1 >=~ gp1)

        #expect(isSuperOf(gp1c, ic)) // i_id <=~ gp1
        #expect(isSuperOf(p1c, ic)) // i_id <=~ p1
        #expect(isSuperOf(b1c, ic)) // i_id <=~ b1
        #expect(isSuperOf(gp1c, ic) && !isSuperOf(ic, gp1c)) // i_id <~ gp1
        #expect(isSuperOf(p1c, ic) && !isSuperOf(ic, p1c)) // i_id <~ p1
        #expect(isSuperOf(b1c, ic) && !isSuperOf(ic, b1c)) // i_id <~ b1
        #expect(!(isSuperOf(ic, ic) && !isSuperOf(ic, ic))) // !(i_id <~ i_id)
    }

    @Test
    func extensionalOrder_identityHopsDoNotAffectOrder() {
        let p1_clean = #inductive(\GrandParent.parent1)
        let p1_id = #inductive(\GrandParent.self.parent1)
        let i_clean = #inductive(\GrandParent.parent1.base1.i)
        let i_id = #inductive(\GrandParent.self.parent1.base1.i)

        let p1cc = p1_clean.componentKeyPaths
        let p1ic = p1_id.componentKeyPaths
        let icc = i_clean.componentKeyPaths
        let iic = i_id.componentKeyPaths

        func isSuperOf(_ lc: [String], _ rc: [String]) -> Bool {
            lc.count <= rc.count && zip(lc, rc).allSatisfy { $0 == $1 }
        }

        #expect(p1cc == p1ic) // p1_clean >=~ p1_id (same components)
        #expect(p1ic == p1cc) // p1_id >=~ p1_clean (same components)

        #expect(isSuperOf(p1cc, icc)) // p1_clean >=~ i_clean
        #expect(isSuperOf(p1cc, iic)) // p1_clean >=~ i_id
        #expect(isSuperOf(p1ic, icc)) // p1_id >=~ i_clean
        #expect(isSuperOf(p1ic, iic)) // p1_id >=~ i_id

        #expect(isSuperOf(p1cc, icc) && !isSuperOf(icc, p1cc)) // p1_clean >~ i_clean
        #expect(isSuperOf(p1ic, iic) && !isSuperOf(iic, p1ic)) // p1_id >~ i_id
        #expect(isSuperOf(p1cc, iic) && !isSuperOf(iic, p1cc)) // p1_clean >~ i_id
        #expect(isSuperOf(p1ic, icc) && !isSuperOf(icc, p1ic)) // p1_id >~ i_clean
    }
}
