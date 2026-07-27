import KeyPathAlgebra
import Testing
@testable import TestFixtures

// MARK: - @Lens macro fixtures for KeyPathAlgebra tests

// These fixtures back the read-only path-algebra and Getter tests (componentKeyPaths ordering,
// `.keyPath` navigation, cross-family comparison against a writable path). Their intent is
// read-only, so they opt out of the writable-by-default with `readOnly: true`, yielding
// `InductiveKeyPath` getter values (D1).

@Lens(keyPath: \Company.division.region.hub, readOnly: true)
struct CompanyDivisionRegionHub {}

@Lens(keyPath: \Company.division, readOnly: true)
struct AlternateDivisionPath {}

/// Two siblings from GrandParent — different first hops, used to verify classify → .unrelated.
@Lens(keyPath: \GrandParent.base3.i, readOnly: true)
struct ViaBase3 {}

@Lens(keyPath: \GrandParent.parent1.i, readOnly: true)
struct ViaParentInt {}

/// Writable-by-default `@Lens` fixture — its `value` is an `InductiveWritableKeyPath` lens
/// (every hop of `\Company.division.region.hub` is a `var`). Backs the lens-law tests.
@Lens(keyPath: \Company.division.region.hub)
struct WritableCompanyHub {}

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

// MARK: - Lens laws (writable @Lens fixture)

/// Verifies the three lens laws for the writable `@Lens` family's `value` (a lawful lens):
/// get∘set, set∘get, and set∘set.
@Suite("Lens laws")
struct LensLawTests {
    private func makeCompany(city: String) -> Company {
        Company(division: Division(region: Region(hub: Hub(city: city))))
    }

    /// get∘set: setting a value then getting it returns that value.
    @Test
    func getSet_returnsSetValue() {
        let lens = WritableCompanyHub.value
        var company = makeCompany(city: "Singapore")
        let newHub = Hub(city: "Tokyo")
        lens.set(&company, to: newHub)
        #expect(lens.get(company).city == "Tokyo")
    }

    /// set∘get: setting the currently-focused value back leaves the whole `Root` unchanged.
    @Test
    func setGet_isIdentity() {
        let lens = WritableCompanyHub.value
        var company = makeCompany(city: "Singapore")
        let before = company.division.region.hub.city
        lens.set(&company, to: lens.get(company))
        #expect(company.division.region.hub.city == before)
    }

    /// set∘set: the second `set` wins — the first written value is overwritten.
    @Test
    func setSet_secondWins() {
        let lens = WritableCompanyHub.value
        var company = makeCompany(city: "Singapore")
        lens.set(&company, to: Hub(city: "Tokyo"))
        lens.set(&company, to: Hub(city: "Nara"))
        #expect(lens.get(company).city == "Nara")
    }

    /// `modify` transforms the focus in place, consistent with get∘set.
    @Test
    func modify_transformsFocusInPlace() {
        let lens = WritableCompanyHub.value
        var company = makeCompany(city: "singapore")
        lens.modify(&company) { $0.city = $0.city.uppercased() }
        #expect(lens.get(company).city == "SINGAPORE")
    }
}
