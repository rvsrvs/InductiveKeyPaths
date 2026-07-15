import KeyPathAlgebra
import Testing
@testable import InductiveKeyPath

// swiftformat:disable redundantSelf
@testable import TestFixtures

// MARK: - Extensional equality (~=) and partial order (>=~, <=~, >~, <~)

//
// Four paths from GrandParent to Int that all represent the same morphism
// after cut-eliminating identity (\.self) hops:
//
//   path1: InductiveKeyPath<_, Parent1,    _>  — no identity hops
//   path2: InductiveKeyPath<_, Parent1,    _>  — identity hops in middle, same Next
//   path3: InductiveKeyPath<_, GrandParent,_>  — leading identity, different Next
//   path4: InductiveKeyPath<_, GrandParent,_>  — more identity hops, different Next
//
// All four share componentKeyPaths == ["parent1", "base1", "i"] once Phase 2 is complete.
// Phase 1 provisional: componentKeyPaths returns [] for all InductiveKeyPath instances.
//
// Intensional equality (==):  same type AND same structure — path1 != path2, path3 != path4.
// Extensional equality (~=):  same component sequence    — all four are mutually ~=.
// Hash:                        aligned with ~=            — all four produce the same hashValue.
// Extensional order (>=~ etc): same cut-eliminated prefix logic, both operands fully generic.

@Suite("InductiveKeyPath extensional equality (~=) and partial order (>=~, <=~, >~, <~)")
struct ExtensionalMatchTests {
    // MARK: - componentKeyPaths cut-elimination (provisional: returns [] until Phase 2)

    @Test
    func identityMiddle_componentKeyPaths_cutEliminated() {
        let path2: InductiveKeyPath<GrandParent, Parent1, Int> =
            #inductive(\GrandParent.parent1.self.base1.self.i)
        #expect(path2.componentKeyPaths == [])
    }

    @Test
    func identityFirst_componentKeyPaths_cutEliminated() {
        let path3: InductiveKeyPath<GrandParent, GrandParent, Int> =
            #inductive(\GrandParent.self.parent1.base1.i)
        #expect(path3.componentKeyPaths == [])
    }

    @Test
    func identityThroughout_componentKeyPaths_cutEliminated() {
        let path4: InductiveKeyPath<GrandParent, GrandParent, Int> =
            #inductive(\GrandParent.self.parent1.self.base1.self.i)
        #expect(path4.componentKeyPaths == [])
    }

    // MARK: - Intensional equality (==): structurally distinct paths are not equal

    @Test
    func sameType_differentStructure_notEqual() {
        // Same Swift type InductiveKeyPath<GrandParent, Parent1, Int>
        // but path2 has extra identity branch nodes — == is structural
        let path1: InductiveKeyPath<GrandParent, Parent1, Int> =
            #inductive(\GrandParent.parent1.base1.i)
        let path2: InductiveKeyPath<GrandParent, Parent1, Int> =
            #inductive(\GrandParent.parent1.self.base1.self.i)
        #expect(path1 != path2)
    }

    @Test
    func sameType_leadingIdentity_differentStructure_notEqual() {
        // Same Swift type InductiveKeyPath<GrandParent, GrandParent, Int>
        let path3: InductiveKeyPath<GrandParent, GrandParent, Int> =
            #inductive(\GrandParent.self.parent1.base1.i)
        let path4: InductiveKeyPath<GrandParent, GrandParent, Int> =
            #inductive(\GrandParent.self.parent1.self.base1.self.i)
        #expect(path3 != path4)
    }

    // MARK: - Extensional equality (~=): same component sequence across Next types

    @Test
    func sameNext_identityMiddle_extensionallyEqual() {
        let path1: InductiveKeyPath<_, Parent1, _> =
            #inductive(\GrandParent.parent1.base1.i)
        let path2: InductiveKeyPath<_, Parent1, _> =
            #inductive(\GrandParent.parent1.self.base1.self.i)
        #expect(path1 ~= path2)
        #expect(path2 ~= path1)
    }

    @Test
    func crossNext_identityFirst_extensionallyEqual() {
        // path1 has Next=Parent1, path3 has Next=GrandParent — different Swift types
        let path1: InductiveKeyPath<GrandParent, Parent1, Int> =
            #inductive(\GrandParent.parent1.base1.i)
        let path3: InductiveKeyPath<GrandParent, GrandParent, Int> =
            #inductive(\GrandParent.self.parent1.base1.i)
        #expect(path1 ~= path3)
        #expect(path3 ~= path1)
    }

    @Test
    func allFour_mutuallyExtensionallyEqual() {
        let path1: InductiveKeyPath<_, Parent1, _> =
            #inductive(\GrandParent.parent1.base1.i)
        let path2: InductiveKeyPath<_, Parent1, _> =
            #inductive(\GrandParent.parent1.self.base1.self.i)
        let path3: InductiveKeyPath<_, GrandParent, _> =
            #inductive(\GrandParent.self.parent1.base1.i)
        let path4: InductiveKeyPath<_, GrandParent, _> =
            #inductive(\GrandParent.self.parent1.self.base1.self.i)

        #expect(path1 ~= path2)
        #expect(path1 ~= path3)
        #expect(path1 ~= path4)
        #expect(path2 ~= path3)
        #expect(path2 ~= path4)
        #expect(path3 ~= path4)
    }

    @Test
    func differentComponentSequence_doesNotExtensionallyMatch() {
        // Both paths go from GrandParent to Int but via different hops
        let viaBase1: InductiveKeyPath<GrandParent, Parent1, Int> =
            #inductive(\GrandParent.parent1.base1.i)
        let viaBase2: InductiveKeyPath<GrandParent, Parent1, Int> =
            InductiveKeyPath(\GrandParent.parent1, InductiveKeyPath(\Parent1.base2, \Base2.i))
        withKnownIssue("Plan 2.2 Phase 1: componentKeyPaths returns [] until Phase 5") {
            #expect(!(viaBase1 ~= viaBase2))
            #expect(!(viaBase2 ~= viaBase1))
        }
    }

    // MARK: - Hash alignment with ~=

    @Test
    func sameType_identityMiddle_sameHash() {
        let path1: InductiveKeyPath<GrandParent, Parent1, Int> =
            #inductive(\GrandParent.parent1.base1.i)
        let path2: InductiveKeyPath<GrandParent, Parent1, Int> =
            #inductive(\GrandParent.parent1.self.base1.self.i)
        #expect(path1.hashValue == path2.hashValue)
    }

    @Test
    func crossNext_allFour_sameHash() {
        let path1: InductiveKeyPath<GrandParent, Parent1, Int> =
            #inductive(\GrandParent.parent1.base1.i)
        let path2: InductiveKeyPath<GrandParent, Parent1, Int> =
            #inductive(\GrandParent.parent1.self.base1.self.i)
        let path3: InductiveKeyPath<GrandParent, GrandParent, Int> =
            #inductive(\GrandParent.self.parent1.base1.i)
        let path4: InductiveKeyPath<GrandParent, GrandParent, Int> =
            #inductive(\GrandParent.self.parent1.self.base1.self.i)

        #expect(path1.hashValue == path2.hashValue)
        #expect(path1.hashValue == path3.hashValue)
        #expect(path1.hashValue == path4.hashValue)
    }

    // MARK: - Extensional partial order (>=~, <=~, >~, <~)

    //
    // Free functions with both operands fully generic — both sides can vary in Next type.
    // Mirrors the intensional >=, <=, >, < (static methods) but symmetric across Next.
    // Unlike ~=, the Value types can differ (a superpath leads to a different destination).

    @Test
    func extensionalSuperpath_reflexivity_sameType() {
        let path1: InductiveKeyPath<GrandParent, Parent1, Int> =
            #inductive(\GrandParent.parent1.base1.i)
        let path2: InductiveKeyPath<GrandParent, Parent1, Int> =
            #inductive(\GrandParent.parent1.self.base1.self.i)
        // Same morphism — mutual superpath (reflexive)
        #expect(path1 >=~ path2)
        #expect(path2 >=~ path1)
        #expect(!(path1 >~ path2))
        #expect(!(path2 >~ path1))
    }

    @Test
    func extensionalSuperpath_reflexivity_crossNext() {
        let path1: InductiveKeyPath<GrandParent, Parent1, Int> =
            #inductive(\GrandParent.parent1.base1.i)
        let path3: InductiveKeyPath<GrandParent, GrandParent, Int> =
            #inductive(\GrandParent.self.parent1.base1.i)
        #expect(path1 >=~ path3)
        #expect(path3 >=~ path1)
        #expect(!(path1 >~ path3))
    }

    @Test
    func extensionalSuperpath_prefixOrder_crossNext() {
        let gp1: InductiveKeyPath<_, Never, _> = #inductive(\GrandParent.self)
        let p1: InductiveKeyPath<_, Never, _> = #inductive(\GrandParent.parent1)
        let b1: InductiveKeyPath<_, Parent1, _> = #inductive(\GrandParent.parent1.base1)
        // i_id: same morphism as a 3-hop path but Next=GrandParent from leading identity
        let i_id: InductiveKeyPath<_, GrandParent, _> = #inductive(\GrandParent.self.parent1.base1.i)

        // identity (empty) is superpath of everything
        #expect(gp1 >=~ p1)
        #expect(gp1 >=~ b1)
        #expect(gp1 >=~ i_id)
        withKnownIssue("Plan 2.2 Phase 1: componentKeyPaths returns [] until Phase 5") {
            #expect(gp1 >~ p1)
            #expect(gp1 >~ i_id)
        }

        // p1 is superpath of b1 and i_id
        #expect(p1 >=~ b1)
        #expect(p1 >=~ i_id)
        withKnownIssue("Plan 2.2 Phase 1: componentKeyPaths returns [] until Phase 5") {
            #expect(p1 >~ i_id)
            #expect(!(p1 >=~ gp1))
        }

        // b1 is superpath of i_id only
        #expect(b1 >=~ i_id)
        withKnownIssue("Plan 2.2 Phase 1: componentKeyPaths returns [] until Phase 5") {
            #expect(!(b1 >=~ p1))
        }
        withKnownIssue("Plan 2.2 Phase 1: componentKeyPaths returns [] until Phase 5") {
            #expect(!(b1 >=~ gp1))
        }

        // subpath direction
        #expect(i_id <=~ gp1)
        #expect(i_id <=~ p1)
        #expect(i_id <=~ b1)
        withKnownIssue("Plan 2.2 Phase 1: componentKeyPaths returns [] until Phase 5") {
            #expect(i_id <~ gp1)
            #expect(i_id <~ p1)
            #expect(i_id <~ b1)
        }
        #expect(!(i_id <~ i_id))
    }

    @Test
    func extensionalOrder_identityHopsDoNotAffectOrder() {
        // Paths with identity hops should order the same as their clean equivalents
        let p1_clean: InductiveKeyPath<GrandParent, Never, Parent1> =
            #inductive(\GrandParent.parent1)
        let p1_id: InductiveKeyPath<GrandParent, GrandParent, Parent1> =
            #inductive(\GrandParent.self.parent1)

        let i_clean: InductiveKeyPath<GrandParent, Parent1, Int> =
            #inductive(\GrandParent.parent1.base1.i)
        let i_id: InductiveKeyPath<GrandParent, GrandParent, Int> =
            #inductive(\GrandParent.self.parent1.base1.i)

        // p1_id and p1_clean represent the same path — mutual superpath (no strict order)
        #expect(p1_clean >=~ p1_id)
        #expect(p1_id >=~ p1_clean)
        #expect(!(p1_clean >~ p1_id))

        // both prefix forms are superpath of both destination forms
        #expect(p1_clean >=~ i_clean)
        #expect(p1_clean >=~ i_id)
        #expect(p1_id >=~ i_clean)
        #expect(p1_id >=~ i_id)

        withKnownIssue("Plan 2.2 Phase 1: componentKeyPaths returns [] until Phase 5") {
            #expect(p1_clean >~ i_clean)
            #expect(p1_id >~ i_id)
            #expect(p1_clean >~ i_id)
            #expect(p1_id >~ i_clean)
        }
    }
}
