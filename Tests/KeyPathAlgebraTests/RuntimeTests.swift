import KeyPathAlgebra
import Testing
@testable import TestFixtures

// MARK: - @Inductive macro fixtures for KeyPathAlgebra tests

@Inductive(keyPath: \Company.division.region.hub)
struct CompanyToHub {}

/// Same Division.components as CompanyToHub.Division — used to verify extensional equality
/// between two keyPath: hierarchies sharing the same first-hop component.
@Inductive(keyPath: \Company.division)
struct AlternateDivisionPath {}

/// Two siblings from GrandParent — different first hops, used to verify classify → .unrelated.
@Inductive(keyPath: \GrandParent.base3.i)
struct ViaBase3 {}

@Inductive(keyPath: \GrandParent.parent1.i)
struct ViaParentInt {}

// MARK: - Runtime tests (black-box)

struct InductiveMacroRuntimeTests {
    @Test
    func leaf_equalsManualLeaf() {
        let ikp: InductiveKeyPath<Base1, Never, Int> = #inductive(\Base1.i)
        let expected = InductiveKeyPath<Base1, Never, Int>(keyPath: \Base1.i, name: "i")
        #expect(expected.isEqual(to: ikp))
    }

    @Test
    func twoComponents_equalsManual() {
        let ikp: InductiveKeyPath<Parent1, Base1, Int> = #inductive(\Parent1.base1.i)
        let expected = InductiveKeyPath(\Parent1.base1, name: "base1", \Base1.i, name: "i")
        #expect(expected.isEqual(to: ikp))
    }

    @Test
    func threeComponents_equalsManual() {
        let ikp: InductiveKeyPath<GrandParent, Parent1, Int> = #inductive(\GrandParent.parent1.base1.i)
        let expected = InductiveKeyPath(
            \GrandParent.parent1, name: "parent1",
            InductiveKeyPath(\Parent1.base1, name: "base1", \Base1.i, name: "i")
        )
        #expect(expected.isEqual(to: ikp))
    }

    @Test
    func sixComponents_deepChain() {
        let ikp: InductiveKeyPath<PrimalAncestor, Ancestor, Int> = #inductive(
            \PrimalAncestor.ancestor.greatGrandParent.grandParent.parent1.base1.i
        )
        let expected = InductiveKeyPath(
            \PrimalAncestor.ancestor, name: "ancestor",
            InductiveKeyPath(
                \Ancestor.greatGrandParent, name: "greatGrandParent",
                InductiveKeyPath(
                    \GreatGrandParent.grandParent, name: "grandParent",
                    InductiveKeyPath(
                        \GrandParent.parent1, name: "parent1",
                        InductiveKeyPath(\Parent1.base1, name: "base1", \Base1.i, name: "i")
                    )
                )
            )
        )
        #expect(expected.isEqual(to: ikp))
    }
}

// MARK: - @Inductive(keyPath:) runtime tests

@Suite("@Inductive(keyPath:) runtime")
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
    func keyPath_navigatesCompanyToHub() {
        #expect(company[keyPath: CompanyToHub.keyPath].city == "Singapore")
    }

    /// Nested struct `value` properties are now plain KeyPaths (the full prefix path).
    @Test
    func division_value_navigatesCompanyToDivision() {
        let div = company[keyPath: CompanyToHub.Division.value]
        #expect(div.region.hub.city == "Singapore")
    }

    @Test
    func region_value_navigatesCompanyToRegion() {
        let reg = company[keyPath: CompanyToHub.Division.Region.value]
        #expect(reg.hub.city == "Singapore")
    }

    @Test
    func hub_value_matchesCompanyToHub_keyPath() {
        // Hub.value = \Root.division.region.hub = CompanyToHub.keyPath (both are the 3-hop path).
        let viaHierarchy = company[keyPath: CompanyToHub.Division.Region.Hub.value]
        let viaRoot = company[keyPath: CompanyToHub.keyPath]
        #expect(viaHierarchy.city == viaRoot.city)
    }

    /// Algebra operators act on LensTypes metatypes (.self), not on plain KeyPath values.
    @Test
    func division_isSuperpath_of_region() {
        #expect(CompanyToHub.Division.self >=~ CompanyToHub.Division.Region.self)
    }

    @Test
    func region_isSuperpath_of_hub() {
        #expect(CompanyToHub.Division.Region.self >=~ CompanyToHub.Division.Region.Hub.self)
    }

    @Test
    func division_isSuperpath_of_hub_transitive() {
        #expect(CompanyToHub.Division.self >=~ CompanyToHub.Division.Region.Hub.self)
    }

    @Test
    func hub_value_equals_companyToHub_keyPath() {
        // Both encode the full \Company.division.region.hub path.
        #expect(CompanyToHub.Division.Region.Hub.value == CompanyToHub.keyPath)
    }

    @Test
    func same_type_extensionally_equal() {
        #expect(CompanyToHub.Division.self ~= CompanyToHub.Division.self)
    }
}
