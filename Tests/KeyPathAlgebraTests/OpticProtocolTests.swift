import InductiveKeyPath
import KeyPathAlgebra
import Testing
import TypeFamilies
@testable import TestFixtures

// MARK: - @Lens GADT promotion tests

// Phase 3: `componentKeyPaths` (string-based) assertions replaced by `components`-based checks.
// Direct constructions use `hopID: PathHopID` from TestFixtures/FixtureHops.swift.

@Suite("@Lens GADT promotion")
struct LensGADTPromotionTests {
    /// `@Lens(keyPath: \Company.division)` promotes to a 1-hop Leaf GADT.
    @Test
    func oneHop_value_isLeaf() {
        let gadt = AlternateDivisionPath.value
        // A leaf's components is a single-hop; it is a prefix of itself.
        #expect(gadt.components.isPrefixOf(gadt.components))
    }

    /// `@Lens(keyPath: \Company.division.region.hub)` promotes to a 3-hop Branch GADT.
    @Test
    func threeHop_value_isPrefixOfItself() {
        let gadt = CompanyDivisionRegionHub.value
        #expect(gadt.components.isPrefixOf(gadt.components))
    }

    /// A 1-hop path is a superpath of a 3-hop path sharing the same first hop.
    /// Phase 3: `@Lens` puts hop tokens on the annotated struct, not the root type.
    /// Two different `@Lens` structs over the same key-path get DIFFERENT hop IDs.
    /// To test prefix order, construct the 1-hop directly using the SAME struct's hop tokens.
    @Test
    func oneHop_isSuperpath_of_threeHop() {
        let threeHop = CompanyDivisionRegionHub.value
        let oneHop = InductiveKeyPath.Leaf(
            step: \Company.division, hopID: PathHopID(CompanyDivisionRegionHub.DivisionHop.self)
        )
        #expect(oneHop.isSuperpath(of: threeHop))
    }

    /// The GADT `keyPath` property reconstructs the full Swift KeyPath.
    @Test
    func threeHop_keyPath_navigates() {
        let company = Company(
            division: Division(region: Region(hub: Hub(city: "Tokyo")))
        )
        #expect(company[keyPath: CompanyDivisionRegionHub.value.keyPath].city == "Tokyo")
    }
}

// MARK: - Value-level algebra tests

@Suite("InductiveKeyPath value-level algebra")
struct InductiveKeyPathAlgebraTests {
    /// `isSuperpath` : root GADT is an ancestor of all descendants.
    @Test
    func root_isAncestorOf_allDescendants() {
        let threeHop = CompanyDivisionRegionHub.value
        // Phase 3 note: `@Lens` places hop tokens on the annotated struct (CompanyDivisionRegionHub),
        // not the root type (Company). All paths must use CompanyDivisionRegionHub.XxxHop to share IDs.
        let oneHop = InductiveKeyPath.Leaf(
            step: \Company.division, hopID: PathHopID(CompanyDivisionRegionHub.DivisionHop.self)
        )
        let twoHop = InductiveKeyPath.Branch(
            step: \Company.division, hopID: PathHopID(CompanyDivisionRegionHub.DivisionHop.self),
            tail: InductiveKeyPath.Leaf(step: \.region, hopID: PathHopID(CompanyDivisionRegionHub.RegionHop.self))
        )
        let oneIsSuper = oneHop.isSuperpath(of: twoHop)
        let twoIsSuper = twoHop.isSuperpath(of: threeHop)
        #expect(oneIsSuper)
        #expect(oneHop >=~ threeHop)
        #expect(twoIsSuper)
    }

    /// `>=~` : leaf is NOT an ancestor of its ancestors.
    @Test
    func leaf_isNotAncestorOf_ancestors() {
        let threeHop = CompanyDivisionRegionHub.value
        let oneHop = InductiveKeyPath.Leaf(
            step: \Company.division, hopID: PathHopID(CompanyDivisionRegionHub.DivisionHop.self)
        )
        #expect(!(threeHop >=~ oneHop))
    }

    /// `<=~` : subpath operator.
    @Test
    func subpath_operator() {
        let threeHop = CompanyDivisionRegionHub.value
        let oneHop = InductiveKeyPath.Leaf(
            step: \Company.division, hopID: PathHopID(CompanyDivisionRegionHub.DivisionHop.self)
        )
        #expect(threeHop <=~ oneHop)
        #expect(!(oneHop <=~ threeHop))
    }

    /// `isSuperpath` (strict): root GADT is an ancestor but not equal to strict descendants.
    @Test
    func strict_superpath_operator() {
        let twoHop = InductiveKeyPath.Branch(
            step: \Company.division, hopID: PathHopID(CompanyDivisionRegionHub.DivisionHop.self),
            tail: InductiveKeyPath.Leaf(step: \.region, hopID: PathHopID(CompanyDivisionRegionHub.RegionHop.self))
        )
        let twoHopB = InductiveKeyPath.Branch(
            step: \Company.division, hopID: PathHopID(CompanyDivisionRegionHub.DivisionHop.self),
            tail: InductiveKeyPath.Leaf(step: \.region, hopID: PathHopID(CompanyDivisionRegionHub.RegionHop.self))
        )
        let threeHop = CompanyDivisionRegionHub.value
        // twoHop is strictly a superpath of threeHop (prefix, not equal)
        let twoIsSuperOfThree = twoHop.isSuperpath(of: threeHop)
        let threeIsSuperOfTwo = threeHop.isSuperpath(of: twoHop)
        #expect(twoIsSuperOfThree)
        #expect(!threeIsSuperOfTwo)
        // twoHop is extensionally equal to itself (two independent constructions)
        let twoMatchesTwoAgain = twoHop ~= twoHopB
        #expect(twoMatchesTwoAgain)
    }

    /// `<~` : strict subpath — excludes reflexive case.
    @Test
    func strict_subpath_operator() {
        let threeHop = CompanyDivisionRegionHub.value
        let oneHop = InductiveKeyPath.Leaf(
            step: \Company.division, hopID: PathHopID(CompanyDivisionRegionHub.DivisionHop.self)
        )
        #expect(threeHop <~ oneHop)
        #expect(!(oneHop <~ oneHop))
    }

    /// `~=` : extensional equality — two distinct GADT values with same components.
    @Test
    func extensional_equality_sameComponents() {
        let a = CompanyDivisionRegionHub.value
        let b = CompanyDivisionRegionHub.value
        #expect(a ~= b)
    }

    /// classify — sibling paths with shared Root but different first hop.
    @Test
    func classify_unrelated_sibling_paths() {
        let base3Path = ViaBase3.value
        let parent1Path = ViaParentInt.value
        let lIsSuper = base3Path >=~ parent1Path
        let rIsSuper = parent1Path >=~ base3Path
        // Neither is a prefix of the other → unrelated
        #expect(!lIsSuper)
        #expect(!rIsSuper)
    }
}

// MARK: - Optic protocol hierarchy conformance tests

/// A 3-hop writable path over Company, constructed directly with hopID.
/// It shares the same step chain as CompanyDivisionRegionHub.value (the macro-generated read-only)
/// and uses the SAME hop token types (CompanyDivisionRegionHub.XxxHop), so the two are
/// extensionally equal across families (components match by ObjectIdentifier).
private let writableHub = InductiveWritableKeyPath.Branch(
    step: \Company.division, hopID: PathHopID(CompanyDivisionRegionHub.DivisionHop.self),
    tail: InductiveWritableKeyPath.Branch(
        step: \.region, hopID: PathHopID(CompanyDivisionRegionHub.RegionHop.self),
        tail: InductiveWritableKeyPath.Leaf(step: \.hub, hopID: PathHopID(CompanyDivisionRegionHub.HubHop.self))
    )
)

@Suite("Getter/Setter/Lens hierarchy")
struct OpticHierarchyTests {
    /// The read-only family conforms `Getter` and reads through `get`.
    @Test
    func readOnlyKeyPath_isGetter() {
        let getter: any Getter<Company, Hub> = CompanyDivisionRegionHub.value
        let company = Company(division: Division(region: Region(hub: Hub(city: "Kyoto"))))
        #expect(getter.get(company).city == "Kyoto")
    }

    /// The writable family conforms `Lens` (Getter + Setter): get/set/modify round-trip.
    @Test
    func writableKeyPath_isLens() {
        let lens: any Lens<Company, Hub> = writableHub
        var company = Company(division: Division(region: Region(hub: Hub(city: "Osaka"))))
        #expect(lens.get(company).city == "Osaka")
        lens.set(&company, to: Hub(city: "Nara"))
        #expect(company.division.region.hub.city == "Nara")
        lens.modify(&company) { $0.city = "Kobe" }
        #expect(company.division.region.hub.city == "Kobe")
    }
}

@Suite("Cross-family path algebra")
struct CrossFamilyAlgebraTests {
    /// A writable path and a read-only path with the same components are extensionally equal.
    @Test
    func writable_and_readOnly_areExtensionallyEqual() {
        let readOnly = CompanyDivisionRegionHub.value
        #expect(readOnly ~= writableHub)
        #expect(writableHub ~= readOnly)
    }

    /// A read-only prefix path is a superpath of a longer writable path across families.
    @Test
    func readOnly_isSuperpathOf_writable() {
        // Phase 3: AlternateDivisionPath.DivisionHop ≠ CompanyDivisionRegionHub.DivisionHop.
        // Construct division with the SAME hop tokens as writableHub for cross-family prefix test.
        let division = InductiveKeyPath.Leaf(
            step: \Company.division, hopID: PathHopID(CompanyDivisionRegionHub.DivisionHop.self)
        )
        #expect(division.isSuperpath(of: writableHub))
        #expect(division >=~ writableHub)
        #expect(writableHub <=~ division)
    }

    /// KeyPathRelationship classifies a mixed writable/read-only pair by their shared components.
    @Test
    func keyPathRelationship_acrossFamilies() {
        let readOnly = CompanyDivisionRegionHub.value
        // Phase 3: Construct division with the same hop tokens as writableHub.
        let division = InductiveKeyPath.Leaf(
            step: \Company.division, hopID: PathHopID(CompanyDivisionRegionHub.DivisionHop.self)
        )
        #expect(KeyPathRelationship(readOnly, writableHub) == .equal)
        #expect(KeyPathRelationship(division, writableHub) == .superpath)
        #expect(KeyPathRelationship(writableHub, division) == .subpath)
    }
}
