import KeyPathAlgebra
import Testing
@testable import InductiveKeyPath
@testable import TestFixtures

// MARK: - Partial order tests (isSuperpath / isSubpath / >=, <=, >, <)

// Fixture paths used throughout this suite:
//   gp1 = #inductive(\GrandParent.self)            → identity, zero components
//   b3  = #inductive(\GrandParent.base3)           → ["base3"]
//   p1  = #inductive(\GrandParent.parent1)         → ["parent1"]
//   b1  = #inductive(\GrandParent.parent1.base1)   → ["parent1", "base1"]
//   i   = #inductive(\GrandParent.parent1.base1.i) → ["parent1", "base1", "i"]

@Suite("InductiveKeyPath partial order (isSuperpath / isSubpath)")
struct InductiveKeyPathPartialOrderTests {
    // MARK: componentKeyPaths

    @Test
    func identity_hasEmptyComponents() {
        let gp1 = InductiveKeyPath.Leaf(step: \GrandParent.self, name: "self")
        #expect(gp1.componentKeyPaths.isEmpty)
    }

    @Test
    func leaf_hasOneComponent() {
        let p1 = InductiveKeyPath.Leaf(step: \GrandParent.parent1, name: "parent1")
        #expect(p1.componentKeyPaths == ["parent1"])
    }

    @Test
    func twoHop_hasTwoComponents() {
        let b1 = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, name: "parent1",
            tail: InductiveKeyPath.Leaf(step: \Parent1.base1, name: "base1")
        )
        #expect(b1.componentKeyPaths == ["parent1", "base1"])
    }

    @Test
    func threeHop_hasThreeComponents() {
        let i = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, name: "parent1",
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, name: "base1",
                tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
            )
        )
        #expect(i.componentKeyPaths == ["parent1", "base1", "i"])
    }

    // MARK: Reflexivity: every path is its own superpath and subpath

    @Test
    func reflexivity() {
        let gp1 = #inductive(\GrandParent.self)
        let b3 = #inductive(\GrandParent.base3)
        let p1 = #inductive(\GrandParent.parent1)
        let b1 = #inductive(\GrandParent.parent1.base1)
        let i = #inductive(\GrandParent.parent1.base1.i)
        let r1 = gp1.isSuperpath(of: gp1)
        let r2 = b3.isSuperpath(of: b3)
        let r3 = p1.isSuperpath(of: p1)
        let r4 = b1.isSuperpath(of: b1)
        let r5 = i.isSuperpath(of: i)
        #expect(r1)
        #expect(r2)
        #expect(r3)
        #expect(r4)
        #expect(r5)
    }

    // MARK: gp1 (identity) is superpath of all

    @Test
    func identity_isSuperpath_of_b3() {
        let gp1 = #inductive(\GrandParent.self)
        let b3 = #inductive(\GrandParent.base3)
        let result = gp1.isSuperpath(of: b3)
        #expect(result)
    }

    @Test
    func identity_isSuperpath_of_p1() {
        let gp1 = #inductive(\GrandParent.self)
        let p1 = #inductive(\GrandParent.parent1)
        let result = gp1.isSuperpath(of: p1)
        #expect(result)
    }

    @Test
    func identity_isSuperpath_of_b1() {
        let gp1 = #inductive(\GrandParent.self)
        let b1 = #inductive(\GrandParent.parent1.base1)
        let result = gp1.isSuperpath(of: b1)
        #expect(result)
    }

    @Test
    func identity_isSuperpath_of_i() {
        let gp1 = #inductive(\GrandParent.self)
        let i = #inductive(\GrandParent.parent1.base1.i)
        let result = gp1.isSuperpath(of: i)
        #expect(result)
    }

    // MARK: p1 is superpath of b1 and i, not of b3

    @Test
    func p1_isSuperpath_of_b1() {
        let p1 = #inductive(\GrandParent.parent1)
        let b1 = #inductive(\GrandParent.parent1.base1)
        let result = p1.isSuperpath(of: b1)
        #expect(result)
    }

    @Test
    func p1_isSuperpath_of_i() {
        let p1 = #inductive(\GrandParent.parent1)
        let i = #inductive(\GrandParent.parent1.base1.i)
        let result = p1.isSuperpath(of: i)
        #expect(result)
    }

    @Test
    func p1_isNotSuperpath_of_b3() {
        let p1 = #inductive(\GrandParent.parent1)
        let b3 = #inductive(\GrandParent.base3)
        let result = p1.isSuperpath(of: b3)
        #expect(!result)
    }

    // MARK: b1 is superpath of i, not of p1 or b3

    @Test
    func b1_isSuperpath_of_i() {
        let b1 = #inductive(\GrandParent.parent1.base1)
        let i = #inductive(\GrandParent.parent1.base1.i)
        let result = b1.isSuperpath(of: i)
        #expect(result)
    }

    @Test
    func b1_isNotSuperpath_of_p1() {
        let b1 = #inductive(\GrandParent.parent1.base1)
        let p1 = #inductive(\GrandParent.parent1)
        let result = b1.isSuperpath(of: p1)
        #expect(!result)
    }

    @Test
    func b1_isNotSuperpath_of_b3() {
        let b1 = #inductive(\GrandParent.parent1.base1)
        let b3 = #inductive(\GrandParent.base3)
        let result = b1.isSuperpath(of: b3)
        #expect(!result)
    }

    // MARK: b3 is superpath of nothing except itself

    @Test
    func b3_isNotSuperpath_of_p1() {
        let b3 = #inductive(\GrandParent.base3)
        let p1 = #inductive(\GrandParent.parent1)
        let result = b3.isSuperpath(of: p1)
        #expect(!result)
    }

    @Test
    func b3_isNotSuperpath_of_b1() {
        let b3 = #inductive(\GrandParent.base3)
        let b1 = #inductive(\GrandParent.parent1.base1)
        let result = b3.isSuperpath(of: b1)
        #expect(!result)
    }

    @Test
    func b3_isNotSuperpath_of_i() {
        let b3 = #inductive(\GrandParent.base3)
        let i = #inductive(\GrandParent.parent1.base1.i)
        let result = b3.isSuperpath(of: i)
        #expect(!result)
    }

    // MARK: isSubpath is the inverse relation

    @Test
    func i_isSubpath_of_gp1_p1_b1() {
        let gp1 = #inductive(\GrandParent.self)
        let p1 = #inductive(\GrandParent.parent1)
        let b1 = #inductive(\GrandParent.parent1.base1)
        let i = #inductive(\GrandParent.parent1.base1.i)
        let r1 = i.isSubpath(of: gp1)
        let r2 = i.isSubpath(of: p1)
        let r3 = i.isSubpath(of: b1)
        let r4 = i.isSubpath(of: i)
        #expect(r1)
        #expect(r2)
        #expect(r3)
        #expect(r4) // reflexive
    }

    @Test
    func b3_isSubpath_only_of_gp1_and_itself() {
        let gp1 = #inductive(\GrandParent.self)
        let b3 = #inductive(\GrandParent.base3)
        let p1 = #inductive(\GrandParent.parent1)
        let b1 = #inductive(\GrandParent.parent1.base1)
        let i = #inductive(\GrandParent.parent1.base1.i)
        let r1 = b3.isSubpath(of: gp1)
        let r2 = b3.isSubpath(of: b3)
        let r3 = b3.isSubpath(of: p1)
        let r4 = b3.isSubpath(of: b1)
        let r5 = b3.isSubpath(of: i)
        #expect(r1)
        #expect(r2)
        #expect(!r3)
        #expect(!r4)
        #expect(!r5)
    }

    // MARK: Partial order properties

    @Test
    func antisymmetry_p1_and_b1() {
        let p1 = #inductive(\GrandParent.parent1)
        let b1 = #inductive(\GrandParent.parent1.base1)
        // p1 ≥ b1 but b1 ≱ p1 (they are not equal)
        let p1SuperOfB1 = p1.isSuperpath(of: b1)
        let b1SuperOfP1 = b1.isSuperpath(of: p1)
        #expect(p1SuperOfB1)
        #expect(!b1SuperOfP1)
    }

    @Test
    func transitivity_gp1_to_p1_to_i() {
        let gp1 = #inductive(\GrandParent.self)
        let p1 = #inductive(\GrandParent.parent1)
        let i = #inductive(\GrandParent.parent1.base1.i)
        let gp1SuperOfP1 = gp1.isSuperpath(of: p1)
        let p1SuperOfI = p1.isSuperpath(of: i)
        let gp1SuperOfI = gp1.isSuperpath(of: i) // transitivity
        #expect(gp1SuperOfP1)
        #expect(p1SuperOfI)
        #expect(gp1SuperOfI)
    }

    @Test
    func transitivity_p1_to_b1_to_i() {
        let p1 = #inductive(\GrandParent.parent1)
        let b1 = #inductive(\GrandParent.parent1.base1)
        let i = #inductive(\GrandParent.parent1.base1.i)
        let p1SuperOfB1 = p1.isSuperpath(of: b1)
        let b1SuperOfI = b1.isSuperpath(of: i)
        let p1SuperOfI = p1.isSuperpath(of: i) // transitivity
        #expect(p1SuperOfB1)
        #expect(b1SuperOfI)
        #expect(p1SuperOfI)
    }

    // MARK: Operators (>=, <=, >, <)

    @Test
    func operators_greaterThanOrEqual_reflexive() {
        let gp1 = InductiveKeyPath.Leaf(step: \GrandParent.self, name: "self")
        let p1 = InductiveKeyPath.Leaf(step: \GrandParent.parent1, name: "parent1")
        let i = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, name: "parent1",
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, name: "base1",
                tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
            )
        )
        #expect(gp1 >= gp1)
        #expect(p1 >= p1)
        #expect(i >= i)
    }

    @Test
    func operators_lessThanOrEqual_reflexive() {
        let gp1 = InductiveKeyPath.Leaf(step: \GrandParent.self, name: "self")
        let i = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, name: "parent1",
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, name: "base1",
                tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
            )
        )
        #expect(gp1 <= gp1)
        #expect(i <= i)
    }

    @Test
    func operators_greaterThanOrEqual_order() {
        let gp1 = InductiveKeyPath.Leaf(step: \GrandParent.self, name: "self")
        let p1 = InductiveKeyPath.Leaf(step: \GrandParent.parent1, name: "parent1")
        let b1 = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, name: "parent1",
            tail: InductiveKeyPath.Leaf(step: \Parent1.base1, name: "base1")
        )
        let i = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, name: "parent1",
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, name: "base1",
                tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
            )
        )
        #expect(gp1 >= p1)
        #expect(gp1 >= b1)
        #expect(gp1 >= i)
        #expect(p1 >= b1)
        #expect(p1 >= i)
        #expect(b1 >= i)
        #expect(!(i >= p1))
        #expect(!(p1 >= gp1))
    }

    @Test
    func operators_lessThanOrEqual_order() {
        let gp1 = InductiveKeyPath.Leaf(step: \GrandParent.self, name: "self")
        let p1 = InductiveKeyPath.Leaf(step: \GrandParent.parent1, name: "parent1")
        let b1 = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, name: "parent1",
            tail: InductiveKeyPath.Leaf(step: \Parent1.base1, name: "base1")
        )
        let i = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, name: "parent1",
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, name: "base1",
                tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
            )
        )
        #expect(i <= b1)
        #expect(i <= p1)
        #expect(i <= gp1)
        #expect(b1 <= p1)
        #expect(b1 <= gp1)
        #expect(p1 <= gp1)
        #expect(!(p1 <= i))
        #expect(!(gp1 <= p1))
    }

    @Test
    func operators_strictGreaterThan() {
        let gp1 = InductiveKeyPath.Leaf(step: \GrandParent.self, name: "self")
        let p1 = InductiveKeyPath.Leaf(step: \GrandParent.parent1, name: "parent1")
        let i = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, name: "parent1",
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, name: "base1",
                tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
            )
        )
        #expect(gp1 > p1)
        #expect(gp1 > i)
        #expect(p1 > i)
        #expect(!(gp1 > gp1)) // not strict
        #expect(!(i > p1))
    }

    @Test
    func operators_strictLessThan() {
        let gp1 = InductiveKeyPath.Leaf(step: \GrandParent.self, name: "self")
        let p1 = InductiveKeyPath.Leaf(step: \GrandParent.parent1, name: "parent1")
        let b1 = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, name: "parent1",
            tail: InductiveKeyPath.Leaf(step: \Parent1.base1, name: "base1")
        )
        let i = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, name: "parent1",
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, name: "base1",
                tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
            )
        )
        #expect(i < b1)
        #expect(i < p1)
        #expect(i < gp1)
        #expect(b1 < p1)
        #expect(!(i < i)) // not strict
        #expect(!(gp1 < p1))
    }
}
