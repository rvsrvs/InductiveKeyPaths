import KeyPathAlgebra
import Testing
@testable import TestFixtures

// MARK: - @Lens macro fixtures for KeyPathAlgebra tests

@Lens(keyPath: \Company.division.region.hub)
struct CompanyDivisionRegionHub {}

@Lens(keyPath: \Company.division)
struct AlternateDivisionPath {}

/// Two siblings from GrandParent — different first hops, used to verify classify → .unrelated.
@Lens(keyPath: \GrandParent.base3.i)
struct ViaBase3 {}

@Lens(keyPath: \GrandParent.parent1.i)
struct ViaParentInt {}

// MARK: - Runtime tests (black-box)

struct InductiveMacroRuntimeTests {
    @Test
    func leaf_equalsManualLeaf() {
        let ikp = #inductive(\Base1.i)
        let expected = InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        let match = expected ~= ikp
        #expect(match)
    }

    @Test
    func twoComponents_equalsManual() {
        let ikp = #inductive(\Parent1.base1.i)
        let expected = InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        )
        let match = expected ~= ikp
        #expect(match)
    }

    @Test
    func threeComponents_equalsManual() {
        let ikp = #inductive(\GrandParent.parent1.base1.i)
        let expected = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, name: "parent1",
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, name: "base1",
                tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
            )
        )
        let match = expected ~= ikp
        #expect(match)
    }

    @Test
    func sixComponents_deepChain() {
        let ikp = #inductive(
            \PrimalAncestor.ancestor.greatGrandParent.grandParent.parent1.base1.i
        )
        let expected = InductiveKeyPath.Branch(
            step: \PrimalAncestor.ancestor, name: "ancestor",
            tail: InductiveKeyPath.Branch(
                step: \Ancestor.greatGrandParent, name: "greatGrandParent",
                tail: InductiveKeyPath.Branch(
                    step: \GreatGrandParent.grandParent, name: "grandParent",
                    tail: InductiveKeyPath.Branch(
                        step: \GrandParent.parent1, name: "parent1",
                        tail: InductiveKeyPath.Branch(
                            step: \Parent1.base1, name: "base1",
                            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
                        )
                    )
                )
            )
        )
        let match = expected ~= ikp
        #expect(match)
    }
}

// MARK: - @Lens(keyPath:) runtime tests

@Suite("@Lens(keyPath:) runtime")
struct DependentTypeRuntimeTests {
    let company = Company(
        division: Division(
            region: Region(
                hub: Hub(city: "Singapore")
            )
        )
    )

    /// The outer struct's `value` is the GADT encoding the full 3-hop path.
    /// Use `.keyPath` to obtain the plain KeyPath for subscript navigation.
    @Test
    func value_isGADT_threeHops() {
        let gadt = CompanyDivisionRegionHub.value
        let componentNames = gadt.componentKeyPaths
        #expect(componentNames == ["division", "region", "hub"])
    }

    @Test
    func keyPath_navigatesCompanyDivisionRegionHub() {
        #expect(company[keyPath: CompanyDivisionRegionHub.value.keyPath].city == "Singapore")
    }

    /// Algebra operators act on InductiveKeyPath values via value-level operators.
    /// `isSuperpath` means "my components are a prefix of rhs's components".
    /// A 2-hop path is a superpath of a 3-hop path sharing the same prefix.
    @Test
    func twoHop_isSuperpath_of_threeHop() {
        let threeHop = CompanyDivisionRegionHub.value
        let twoHop = #inductive(\Company.division.region)
        let result = twoHop.isSuperpath(of: threeHop)
        #expect(result)
    }

    @Test
    func oneHop_isSuperpath_of_threeHop() {
        let oneHop = AlternateDivisionPath.value
        let threeHop = CompanyDivisionRegionHub.value
        #expect(oneHop >= threeHop)
    }

    @Test
    func same_GADT_extensionally_equal() {
        let a = CompanyDivisionRegionHub.value
        let b = CompanyDivisionRegionHub.value
        #expect(a ~= b)
    }

    @Test
    func siblings_unrelated() {
        let base3Path = ViaBase3.value
        let parent1Path = ViaParentInt.value
        #expect(!(base3Path >= parent1Path))
        #expect(!(parent1Path >= base3Path))
    }
}
