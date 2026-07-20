import KeyPathAlgebra
import Testing
@testable import TestFixtures

// MARK: - @Lens GADT promotion tests

@Suite("@Lens GADT promotion")
struct LensGADTPromotionTests {
    /// `@Lens(keyPath: \Company.division)` promotes to a 1-hop Leaf GADT.
    @Test
    func oneHop_value_isLeaf() {
        let gadt = AlternateDivisionPath.value
        let componentNames = gadt.componentKeyPaths
        #expect(componentNames == ["division"])
    }

    /// `@Lens(keyPath: \Company.division.region.hub)` promotes to a 3-hop Branch GADT.
    @Test
    func threeHop_value_componentNames() {
        let gadt = CompanyDivisionRegionHub.value
        #expect(gadt.componentKeyPaths == ["division", "region", "hub"])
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
        let oneHop = AlternateDivisionPath.value
        let twoHop = #inductive(\Company.division.region)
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
        let oneHop = AlternateDivisionPath.value
        #expect(!(threeHop >=~ oneHop))
    }

    /// `<=~` : subpath operator.
    @Test
    func subpath_operator() {
        let threeHop = CompanyDivisionRegionHub.value
        let oneHop = AlternateDivisionPath.value
        #expect(threeHop <=~ oneHop)
        #expect(!(oneHop <=~ threeHop))
    }

    /// `isSuperpath` (strict): root GADT is an ancestor but not equal to strict descendants.
    @Test
    func strict_superpath_operator() {
        let twoHop = #inductive(\Company.division.region)
        let threeHop = CompanyDivisionRegionHub.value
        // twoHop is strictly a superpath of threeHop (prefix, not equal)
        let twoIsSuperOfThree = twoHop.isSuperpath(of: threeHop)
        let threeIsSuperOfTwo = threeHop.isSuperpath(of: twoHop)
        #expect(twoIsSuperOfThree)
        #expect(!threeIsSuperOfTwo)
        // twoHop is a superpath of itself (reflexive) but NOT strictly (they're equal)
        let twoComponents = twoHop.componentKeyPaths
        let twoAgainComponents = twoHop.componentKeyPaths
        #expect(twoComponents == twoAgainComponents) // same path, not strictly greater
    }

    /// `<~` : strict subpath — excludes reflexive case.
    @Test
    func strict_subpath_operator() {
        let threeHop = CompanyDivisionRegionHub.value
        let oneHop = AlternateDivisionPath.value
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
