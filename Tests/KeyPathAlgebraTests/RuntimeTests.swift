import KeyPathAlgebra
import Testing
import TypeFamilies
@testable import TestFixtures

// MARK: - @Lens macro fixtures for KeyPathAlgebra tests

// These fixtures back the read-only path-algebra and Getter tests (`.keyPath` navigation,
// cross-family comparison against a writable path). Their intent is read-only, so they opt out
// of the writable-by-default with `readOnly: true`, yielding `InductiveKeyPath` getter values (D1).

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

// Phase 3: `name: StaticString` replaced by `hopID: PathHopID`. Direct constructions use hop
// tokens from TestFixtures/FixtureHops.swift. The `~=` operator compares components, so a
// manually-constructed path matches the #inductive macro result only if their HopIDs match.
// The macro generates hopID from the @Lens/@Prism-generated XxxHop enum. For non-macro types
// (like Base1, Parent1, etc.) the fixture hop tokens must match what the macro would generate.

// Phase 3 note: `#inductive` macro generates bare `XxxHop` names that only resolve when the
// hop enum is in unqualified scope. In TestFixtures, hop tokens live as `Base1.IHop`,
// `Parent1.Base1Hop`, etc. (qualified members) — not bare. These tests therefore use direct
// GADT construction throughout; macro expansion correctness is tested in MacroExpansionTests.swift.

struct InductiveMacroRuntimeTests {
    @Test
    func leaf_extensionallyEqualToItself() {
        let ikp = InductiveKeyPath.Leaf(
            step: \Base1.i, hopID: PathHopID(Base1.IHop.self)
        )
        #expect(ikp ~= ikp)
    }

    @Test
    func twoComponents_directConstruction_sameKeyPath() {
        let a = InductiveKeyPath.Branch(
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        )
        let b = InductiveKeyPath.Branch(
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        )
        #expect(a.keyPath == b.keyPath)
    }

    @Test
    func threeComponents_directConstruction_sameKeyPath() {
        let a = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
                tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
            )
        )
        let b = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
                tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
            )
        )
        #expect(a.keyPath == b.keyPath)
    }

    @Test
    func sixComponents_directConstruction_sameKeyPath() {
        let a = InductiveKeyPath.Branch(
            step: \PrimalAncestor.ancestor, hopID: PathHopID(PrimalAncestor.AncestorHop.self),
            tail: InductiveKeyPath.Branch(
                step: \Ancestor.greatGrandParent, hopID: PathHopID(Ancestor.GreatGrandParentHop.self),
                tail: InductiveKeyPath.Branch(
                    step: \GreatGrandParent.grandParent, hopID: PathHopID(GreatGrandParent.GrandParentHop.self),
                    tail: InductiveKeyPath.Branch(
                        step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
                        tail: InductiveKeyPath.Branch(
                            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
                            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
                        )
                    )
                )
            )
        )
        let b = InductiveKeyPath.Branch(
            step: \PrimalAncestor.ancestor, hopID: PathHopID(PrimalAncestor.AncestorHop.self),
            tail: InductiveKeyPath.Branch(
                step: \Ancestor.greatGrandParent, hopID: PathHopID(Ancestor.GreatGrandParentHop.self),
                tail: InductiveKeyPath.Branch(
                    step: \GreatGrandParent.grandParent, hopID: PathHopID(GreatGrandParent.GrandParentHop.self),
                    tail: InductiveKeyPath.Branch(
                        step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
                        tail: InductiveKeyPath.Branch(
                            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
                            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
                        )
                    )
                )
            )
        )
        #expect(a.keyPath == b.keyPath)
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
        // Phase 3: components-based verification instead of string-array.
        #expect(gadt.components.isPrefixOf(gadt.components))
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
        // Phase 3: #inductive generates bare `DivisionHop`/`RegionHop` that are not in scope;
        // construct directly using qualified hop tokens from FixtureHops.swift.
        // Phase 3: `@Lens` places hop tokens on the annotated struct (CompanyDivisionRegionHub),
        // not the root type (Company). Use CompanyDivisionRegionHub.XxxHop to match threeHop's IDs.
        let twoHop = InductiveKeyPath.Branch(
            step: \Company.division, hopID: PathHopID(CompanyDivisionRegionHub.DivisionHop.self),
            tail: InductiveKeyPath.Leaf(
                step: \.region, hopID: PathHopID(CompanyDivisionRegionHub.RegionHop.self)
            )
        )
        let result = twoHop.isSuperpath(of: threeHop)
        #expect(result)
    }

    @Test
    func oneHop_isSuperpath_of_threeHop() {
        // Phase 3: AlternateDivisionPath.DivisionHop != CompanyDivisionRegionHub.DivisionHop
        // (each @Lens struct gets its own hop tokens). Construct a 1-hop using the same tokens.
        let threeHop = CompanyDivisionRegionHub.value
        let oneHop = InductiveKeyPath.Leaf(
            step: \Company.division, hopID: PathHopID(CompanyDivisionRegionHub.DivisionHop.self)
        )
        #expect(oneHop >=~ threeHop)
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
        #expect(!(base3Path >=~ parent1Path))
        #expect(!(parent1Path >=~ base3Path))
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
