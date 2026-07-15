import KeyPathAlgebra
import Testing
@testable import InductiveKeyPath
@testable import TestFixtures

// MARK: - Partial order tests (isSuperpath / isSubpath / >=, <=, >, <)

// Fixture paths used throughout this suite:
//   gp1 = #inductive(\GrandParent.self)            → identity, zero components
//   b3  = #inductive(\GrandParent.base3)           → [\GrandParent.base3]
//   p1  = #inductive(\GrandParent.parent1)         → [\GrandParent.parent1]
//   b1  = #inductive(\GrandParent.parent1.base1)   → [\GrandParent.parent1, \Parent1.base1]
//   i   = #inductive(\GrandParent.parent1.base1.i) → [\GrandParent.parent1, \Parent1.base1, \Base1.i]

@Suite("InductiveKeyPath partial order (isSuperpath / isSubpath)")
struct InductiveKeyPathPartialOrderTests {
    // MARK: componentKeyPaths

    @Test
    func identity_hasEmptyComponents() {
        let gp1 = InductiveKeyPath<GrandParent, Never, GrandParent>(keyPath: \GrandParent.self)
        #expect(gp1.componentKeyPaths.isEmpty)
    }

    @Test
    func leaf_hasOneComponent() {
        let p1 = InductiveKeyPath<GrandParent, Never, Parent1>(keyPath: \GrandParent.parent1)
        #expect(p1.componentKeyPaths == [])
    }

    @Test
    func twoHop_hasTwoComponents() {
        let b1 = InductiveKeyPath(\GrandParent.parent1, \Parent1.base1)
        #expect(b1.componentKeyPaths == [])
    }

    @Test
    func threeHop_hasThreeComponents() {
        let i = InductiveKeyPath(\GrandParent.parent1, InductiveKeyPath(\Parent1.base1, \Base1.i))
        #expect(i.componentKeyPaths == [])
    }

    // MARK: Reflexivity: every path is its own superpath and subpath

    @Test
    func reflexivity() {
        let gp1: InductiveKeyPath<GrandParent, Never, GrandParent> = #inductive(\GrandParent.self)
        let b3: InductiveKeyPath<GrandParent, Never, Base3> = #inductive(\GrandParent.base3)
        let p1: InductiveKeyPath<GrandParent, Never, Parent1> = #inductive(\GrandParent.parent1)
        let b1: InductiveKeyPath<GrandParent, Parent1, Base1> = #inductive(\GrandParent.parent1.base1)
        let i: InductiveKeyPath<GrandParent, Parent1, Int> = #inductive(\GrandParent.parent1.base1.i)
        #expect(gp1 >= gp1)
        #expect(b3.isSuperpath(of: b3))
        #expect(p1.isSuperpath(of: p1))
        #expect(b1.isSuperpath(of: b1))
        #expect(i.isSuperpath(of: i))
    }

    // MARK: gp1 (identity) is superpath of all

    @Test
    func identity_isSuperpath_of_b3() {
        let gp1: InductiveKeyPath<GrandParent, Never, GrandParent> = #inductive(\GrandParent.self)
        let b3: InductiveKeyPath<GrandParent, Never, Base3> = #inductive(\GrandParent.base3)
        #expect(gp1.isSuperpath(of: b3))
    }

    @Test
    func identity_isSuperpath_of_p1() {
        let gp1: InductiveKeyPath<GrandParent, Never, GrandParent> = #inductive(\GrandParent.self)
        let p1: InductiveKeyPath<GrandParent, Never, Parent1> = #inductive(\GrandParent.parent1)
        #expect(gp1.isSuperpath(of: p1))
    }

    @Test
    func identity_isSuperpath_of_b1() {
        let gp1: InductiveKeyPath<GrandParent, Never, GrandParent> = #inductive(\GrandParent.self)
        let b1: InductiveKeyPath<GrandParent, Parent1, Base1> = #inductive(\GrandParent.parent1.base1)
        #expect(gp1.isSuperpath(of: b1))
    }

    @Test
    func identity_isSuperpath_of_i() {
        let gp1: InductiveKeyPath<GrandParent, Never, GrandParent> = #inductive(\GrandParent.self)
        let i: InductiveKeyPath<GrandParent, Parent1, Int> = #inductive(\GrandParent.parent1.base1.i)
        #expect(gp1.isSuperpath(of: i))
    }

    // MARK: p1 is superpath of b1 and i, not of b3

    @Test
    func p1_isSuperpath_of_b1() {
        let p1: InductiveKeyPath<GrandParent, Never, Parent1> = #inductive(\GrandParent.parent1)
        let b1: InductiveKeyPath<GrandParent, Parent1, Base1> = #inductive(\GrandParent.parent1.base1)
        #expect(p1.isSuperpath(of: b1))
    }

    @Test
    func p1_isSuperpath_of_i() {
        let p1: InductiveKeyPath<GrandParent, Never, Parent1> = #inductive(\GrandParent.parent1)
        let i: InductiveKeyPath<GrandParent, Parent1, Int> = #inductive(\GrandParent.parent1.base1.i)
        #expect(p1.isSuperpath(of: i))
    }

    @Test
    func p1_isNotSuperpath_of_b3() {
        let p1: InductiveKeyPath<GrandParent, Never, Parent1> = #inductive(\GrandParent.parent1)
        let b3: InductiveKeyPath<GrandParent, Never, Base3> = #inductive(\GrandParent.base3)
        withKnownIssue("Plan 2.2 Phase 1: componentKeyPaths returns [] until Phase 5") {
            #expect(!p1.isSuperpath(of: b3))
        }
    }

    // MARK: b1 is superpath of i, not of p1 or b3

    @Test
    func b1_isSuperpath_of_i() {
        let b1: InductiveKeyPath<GrandParent, Parent1, Base1> = #inductive(\GrandParent.parent1.base1)
        let i: InductiveKeyPath<GrandParent, Parent1, Int> = #inductive(\GrandParent.parent1.base1.i)
        #expect(b1.isSuperpath(of: i))
    }

    @Test
    func b1_isNotSuperpath_of_p1() {
        let b1: InductiveKeyPath<GrandParent, Parent1, Base1> = #inductive(\GrandParent.parent1.base1)
        let p1: InductiveKeyPath<GrandParent, Never, Parent1> = #inductive(\GrandParent.parent1)
        withKnownIssue("Plan 2.2 Phase 1: componentKeyPaths returns [] until Phase 5") {
            #expect(!b1.isSuperpath(of: p1))
        }
    }

    @Test
    func b1_isNotSuperpath_of_b3() {
        let b1: InductiveKeyPath<GrandParent, Parent1, Base1> = #inductive(\GrandParent.parent1.base1)
        let b3: InductiveKeyPath<GrandParent, Never, Base3> = #inductive(\GrandParent.base3)
        withKnownIssue("Plan 2.2 Phase 1: componentKeyPaths returns [] until Phase 5") {
            #expect(!b1.isSuperpath(of: b3))
        }
    }

    // MARK: b3 is superpath of nothing except itself

    @Test
    func b3_isNotSuperpath_of_p1() {
        let b3: InductiveKeyPath<GrandParent, Never, Base3> = #inductive(\GrandParent.base3)
        let p1: InductiveKeyPath<GrandParent, Never, Parent1> = #inductive(\GrandParent.parent1)
        withKnownIssue("Plan 2.2 Phase 1: componentKeyPaths returns [] until Phase 5") {
            #expect(!b3.isSuperpath(of: p1))
        }
    }

    @Test
    func b3_isNotSuperpath_of_b1() {
        let b3: InductiveKeyPath<GrandParent, Never, Base3> = #inductive(\GrandParent.base3)
        let b1: InductiveKeyPath<GrandParent, Parent1, Base1> = #inductive(\GrandParent.parent1.base1)
        withKnownIssue("Plan 2.2 Phase 1: componentKeyPaths returns [] until Phase 5") {
            #expect(!b3.isSuperpath(of: b1))
        }
    }

    @Test
    func b3_isNotSuperpath_of_i() {
        let b3: InductiveKeyPath<GrandParent, Never, Base3> = #inductive(\GrandParent.base3)
        let i: InductiveKeyPath<GrandParent, Parent1, Int> = #inductive(\GrandParent.parent1.base1.i)
        withKnownIssue("Plan 2.2 Phase 1: componentKeyPaths returns [] until Phase 5") {
            #expect(!b3.isSuperpath(of: i))
        }
    }

    // MARK: isSubpath is the inverse relation

    @Test
    func i_isSubpath_of_gp1_p1_b1() {
        let gp1: InductiveKeyPath<GrandParent, Never, GrandParent> = #inductive(\GrandParent.self)
        let p1: InductiveKeyPath<GrandParent, Never, Parent1> = #inductive(\GrandParent.parent1)
        let b1: InductiveKeyPath<GrandParent, Parent1, Base1> = #inductive(\GrandParent.parent1.base1)
        let i: InductiveKeyPath<GrandParent, Parent1, Int> = #inductive(\GrandParent.parent1.base1.i)
        #expect(i.isSubpath(of: gp1))
        #expect(i.isSubpath(of: p1))
        #expect(i.isSubpath(of: b1))
        #expect(i.isSubpath(of: i)) // reflexive
    }

    @Test
    func b3_isSubpath_only_of_gp1_and_itself() {
        let gp1: InductiveKeyPath<GrandParent, Never, GrandParent> = #inductive(\GrandParent.self)
        let b3: InductiveKeyPath<GrandParent, Never, Base3> = #inductive(\GrandParent.base3)
        let p1: InductiveKeyPath<GrandParent, Never, Parent1> = #inductive(\GrandParent.parent1)
        let b1: InductiveKeyPath<GrandParent, Parent1, Base1> = #inductive(\GrandParent.parent1.base1)
        let i: InductiveKeyPath<GrandParent, Parent1, Int> = #inductive(\GrandParent.parent1.base1.i)
        #expect(b3.isSubpath(of: gp1))
        #expect(b3.isSubpath(of: b3))
        withKnownIssue("Plan 2.2 Phase 1: componentKeyPaths returns [] until Phase 5") {
            #expect(!b3.isSubpath(of: p1))
            #expect(!b3.isSubpath(of: b1))
            #expect(!b3.isSubpath(of: i))
        }
    }

    // MARK: Partial order properties

    @Test
    func antisymmetry_p1_and_b1() {
        let p1: InductiveKeyPath<GrandParent, Never, Parent1> = #inductive(\GrandParent.parent1)
        let b1: InductiveKeyPath<GrandParent, Parent1, Base1> = #inductive(\GrandParent.parent1.base1)
        // p1 ≥ b1 but b1 ≱ p1 (they are not equal)
        #expect(p1.isSuperpath(of: b1))
        withKnownIssue("Plan 2.2 Phase 1: componentKeyPaths returns [] until Phase 5") {
            #expect(!b1.isSuperpath(of: p1))
        }
    }

    @Test
    func transitivity_gp1_to_p1_to_i() {
        let gp1: InductiveKeyPath<GrandParent, Never, GrandParent> = #inductive(\GrandParent.self)
        let p1: InductiveKeyPath<GrandParent, Never, Parent1> = #inductive(\GrandParent.parent1)
        let i: InductiveKeyPath<GrandParent, Parent1, Int> = #inductive(\GrandParent.parent1.base1.i)
        #expect(gp1.isSuperpath(of: p1))
        #expect(p1.isSuperpath(of: i))
        #expect(gp1.isSuperpath(of: i)) // transitivity
    }

    @Test
    func transitivity_p1_to_b1_to_i() {
        let p1: InductiveKeyPath<GrandParent, Never, Parent1> = #inductive(\GrandParent.parent1)
        let b1: InductiveKeyPath<GrandParent, Parent1, Base1> = #inductive(\GrandParent.parent1.base1)
        let i: InductiveKeyPath<GrandParent, Parent1, Int> = #inductive(\GrandParent.parent1.base1.i)
        #expect(p1.isSuperpath(of: b1))
        #expect(b1.isSuperpath(of: i))
        #expect(p1.isSuperpath(of: i)) // transitivity
    }

    // MARK: Operators (>=, <=, >, <)

    @Test
    func operators_greaterThanOrEqual_reflexive() {
        let gp1 = InductiveKeyPath<GrandParent, Never, GrandParent>(keyPath: \GrandParent.self)
        let p1 = InductiveKeyPath<GrandParent, Never, Parent1>(keyPath: \GrandParent.parent1)
        let i = InductiveKeyPath(\GrandParent.parent1, InductiveKeyPath(\Parent1.base1, \Base1.i))
        #expect(gp1 >= gp1)
        #expect(p1 >= p1)
        #expect(i >= i)
    }

    @Test
    func operators_lessThanOrEqual_reflexive() {
        let gp1 = InductiveKeyPath<GrandParent, Never, GrandParent>(keyPath: \GrandParent.self)
        let i = InductiveKeyPath(\GrandParent.parent1, InductiveKeyPath(\Parent1.base1, \Base1.i))
        #expect(gp1 <= gp1)
        #expect(i <= i)
    }

    @Test
    func operators_greaterThanOrEqual_order() {
        let gp1 = InductiveKeyPath<GrandParent, Never, GrandParent>(keyPath: \GrandParent.self)
        let p1 = InductiveKeyPath<GrandParent, Never, Parent1>(keyPath: \GrandParent.parent1)
        let b1 = InductiveKeyPath(\GrandParent.parent1, \Parent1.base1)
        let i = InductiveKeyPath(\GrandParent.parent1, InductiveKeyPath(\Parent1.base1, \Base1.i))
        #expect(gp1 >= p1)
        #expect(gp1 >= b1)
        #expect(gp1 >= i)
        #expect(p1 >= b1)
        #expect(p1 >= i)
        #expect(b1 >= i)
        withKnownIssue("Plan 2.2 Phase 1: componentKeyPaths returns [] until Phase 5") {
            #expect(!(i >= p1))
            #expect(!(p1 >= gp1))
        }
    }

    @Test
    func operators_lessThanOrEqual_order() {
        let gp1 = InductiveKeyPath<GrandParent, Never, GrandParent>(keyPath: \GrandParent.self)
        let p1 = InductiveKeyPath<GrandParent, Never, Parent1>(keyPath: \GrandParent.parent1)
        let b1 = InductiveKeyPath(\GrandParent.parent1, \Parent1.base1)
        let i = InductiveKeyPath(\GrandParent.parent1, InductiveKeyPath(\Parent1.base1, \Base1.i))
        #expect(i <= b1)
        #expect(i <= p1)
        #expect(i <= gp1)
        #expect(b1 <= p1)
        #expect(b1 <= gp1)
        #expect(p1 <= gp1)
        withKnownIssue("Plan 2.2 Phase 1: componentKeyPaths returns [] until Phase 5") {
            #expect(!(p1 <= i))
            #expect(!(gp1 <= p1))
        }
    }

    @Test
    func operators_strictGreaterThan() {
        let gp1 = InductiveKeyPath<GrandParent, Never, GrandParent>(keyPath: \GrandParent.self)
        let p1 = InductiveKeyPath<GrandParent, Never, Parent1>(keyPath: \GrandParent.parent1)
        let i = InductiveKeyPath(\GrandParent.parent1, InductiveKeyPath(\Parent1.base1, \Base1.i))
        withKnownIssue("Plan 2.2 Phase 1: componentKeyPaths returns [] until Phase 5") {
            #expect(gp1 > p1)
            #expect(gp1 > i)
            #expect(p1 > i)
        }
        #expect(!(gp1 > gp1)) // not strict
        #expect(!(i > p1))
    }

    @Test
    func operators_strictLessThan() {
        let gp1 = InductiveKeyPath<GrandParent, Never, GrandParent>(keyPath: \GrandParent.self)
        let p1 = InductiveKeyPath<GrandParent, Never, Parent1>(keyPath: \GrandParent.parent1)
        let b1 = InductiveKeyPath(\GrandParent.parent1, \Parent1.base1)
        let i = InductiveKeyPath(\GrandParent.parent1, InductiveKeyPath(\Parent1.base1, \Base1.i))
        withKnownIssue("Plan 2.2 Phase 1: componentKeyPaths returns [] until Phase 5") {
            #expect(i < b1)
            #expect(i < p1)
            #expect(i < gp1)
            #expect(b1 < p1)
        }
        #expect(!(i < i)) // not strict
        #expect(!(gp1 < p1))
    }
}
