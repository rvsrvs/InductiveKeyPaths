import KeyPathAlgebra
import Testing
@testable import TestFixtures

// MARK: - @Lens macro fixtures for KeyPathAlgebra tests

@Lens(keyPath: \Company.division.region.hub)
struct CompanyDivisionRegionHub {}

/// Same Division.components as CompanyDivisionRegionHub.Division — used to verify extensional equality
/// between two keyPath: hierarchies sharing the same first-hop component.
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
        #expect(expected ~= ikp)
    }

    @Test
    func twoComponents_equalsManual() {
        let ikp = #inductive(\Parent1.base1.i)
        let expected = InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        )
        #expect(expected ~= ikp)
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
        #expect(expected ~= ikp)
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
        #expect(expected ~= ikp)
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

    /// After Phase 4, the outer struct's `value` is the identity path (\Root.self).
    /// Use the generated `keyPath` static for full-path traversal.
    @Test
    func keyPath_navigatesCompanyDivisionRegionHub() {
        #expect(company[keyPath: CompanyDivisionRegionHub.keyPath].city == "Singapore")
    }

    /// Nested struct `value` properties are now plain KeyPaths (the full prefix path).
    @Test
    func division_value_navigatesCompanyToDivision() {
        let div = company[keyPath: CompanyDivisionRegionHub.Division.value]
        #expect(div.region.hub.city == "Singapore")
    }

    @Test
    func region_value_navigatesCompanyToRegion() {
        let reg = company[keyPath: CompanyDivisionRegionHub.Division.Region.value]
        #expect(reg.hub.city == "Singapore")
    }

    @Test
    func hub_value_matchesCompanyDivisionRegionHub_keyPath() {
        // Hub.value = \Root.division.region.hub = CompanyDivisionRegionHub.keyPath (both are the 3-hop path).
        let viaHierarchy = company[keyPath: CompanyDivisionRegionHub.Division.Region.Hub.value]
        let viaRoot = company[keyPath: CompanyDivisionRegionHub.keyPath]
        #expect(viaHierarchy.city == viaRoot.city)
    }

    /// Algebra operators act on LensTypes metatypes (.self), not on plain KeyPath values.
    @Test
    func division_isSuperpath_of_region() {
        #expect(CompanyDivisionRegionHub.Division.self >=~ CompanyDivisionRegionHub.Division.Region.self)
    }

    @Test
    func region_isSuperpath_of_hub() {
        #expect(CompanyDivisionRegionHub.Division.Region.self >=~ CompanyDivisionRegionHub.Division.Region.Hub.self)
    }

    @Test
    func division_isSuperpath_of_hub_transitive() {
        #expect(CompanyDivisionRegionHub.Division.self >=~ CompanyDivisionRegionHub.Division.Region.Hub.self)
    }

    @Test
    func hub_value_equals_CompanyDivisionRegionHub_keyPath() {
        // Both encode the full \Company.division.region.hub path.
        #expect(CompanyDivisionRegionHub.Division.Region.Hub.value == CompanyDivisionRegionHub.keyPath)
    }

    @Test
    func same_type_extensionally_equal() {
        #expect(CompanyDivisionRegionHub.Division.self ~= CompanyDivisionRegionHub.Division.self)
    }
}
