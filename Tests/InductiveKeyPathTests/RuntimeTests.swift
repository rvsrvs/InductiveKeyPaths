import InductiveKeyPath
import Testing

// MARK: - @Inductive(rootKeyPath:) macro under test

@Inductive(rootKeyPath: \Company.division.region.hub)
struct CompanyToHub {}

// MARK: - Runtime tests (black-box)

struct InductiveMacroRuntimeTests {

    @Test func leaf_equalsManualLeaf() {
        let ikp: InductiveKeyPath<Base1, Never, Int> = #inductive(\Base1.i)
        let expected = InductiveKeyPath<Base1, Never, Int>(keyPath: \Base1.i)
        #expect(expected.isEqual(to: ikp))
    }

    @Test func twoComponents_equalsManual() {
        let ikp: InductiveKeyPath<Parent1, Base1, Int> = #inductive(\Parent1.base1.i)
        let expected = InductiveKeyPath(\Parent1.base1, \Base1.i)
        #expect(expected.isEqual(to: ikp))
    }

    @Test func threeComponents_equalsManual() {
        let ikp: InductiveKeyPath<GrandParent, Parent1, Int> = #inductive(\GrandParent.parent1.base1.i)
        let expected = InductiveKeyPath(\GrandParent.parent1, InductiveKeyPath(\Parent1.base1, \Base1.i))
        #expect(expected.isEqual(to: ikp))
    }

    @Test func sixComponents_deepChain() {
        let ikp: InductiveKeyPath<PrimalAncestor, Ancestor, Int> = #inductive(\PrimalAncestor.ancestor.greatGrandParent.grandParent.parent1.base1.i)
        let expected = InductiveKeyPath(
            \PrimalAncestor.ancestor,
            InductiveKeyPath(
                \Ancestor.greatGrandParent,
                InductiveKeyPath(
                    \GreatGrandParent.grandParent,
                    InductiveKeyPath(
                        \GrandParent.parent1,
                        InductiveKeyPath(\Parent1.base1, \Base1.i)
                    )
                )
            )
        )
        #expect(expected.isEqual(to: ikp))
    }
}

// MARK: - @Inductive(rootKeyPath:) runtime tests

@Suite("@Inductive(rootKeyPath:) runtime")
struct DependentTypeRuntimeTests {

    let company = Company(
        division: Division(
            region: Region(
                hub: Hub(city: "Singapore")
            )
        )
    )

    @Test func value_keyPath_navigatesCompanyToHub() {
        #expect(company[keyPath: CompanyToHub.value.keyPath].city == "Singapore")
    }

    @Test func division_value_keyPath_navigatesCompanyToDivision() {
        let div = company[keyPath: CompanyToHub.Division.value.keyPath]
        #expect(div.region.hub.city == "Singapore")
    }

    @Test func region_value_keyPath_navigatesCompanyToRegion() {
        let reg = company[keyPath: CompanyToHub.Division.Region.value.keyPath]
        #expect(reg.hub.city == "Singapore")
    }

    @Test func hub_value_keyPath_matchesCompanyToHub_value() {
        let viaHierarchy = company[keyPath: CompanyToHub.Division.Region.Hub.value.keyPath]
        let viaRoot      = company[keyPath: CompanyToHub.value.keyPath]
        #expect(viaHierarchy.city == viaRoot.city)
    }

    @Test func division_isSuperpath_of_region() {
        #expect(CompanyToHub.Division.value >=~ CompanyToHub.Division.Region.value)
    }

    @Test func region_isSuperpath_of_hub() {
        #expect(CompanyToHub.Division.Region.value >=~ CompanyToHub.Division.Region.Hub.value)
    }

    @Test func division_isSuperpath_of_hub_transitive() {
        #expect(CompanyToHub.Division.value >=~ CompanyToHub.Division.Region.Hub.value)
    }

    @Test func hub_value_equals_companyToHub_value() {
        // Both encode the full \Company.division.region.hub path.
        #expect(CompanyToHub.Division.Region.Hub.value == CompanyToHub.value)
    }

    @Test func same_type_extensionally_equal() {
        let v1 = CompanyToHub.Division.value
        #expect(v1 ~= v1)
    }
}
