import KeyPathAlgebra
import Testing
@testable import TestFixtures

// MARK: - Phase 5.1 — Protocol conformance tests

@Suite("Optic protocol conformance")
struct OpticProtocolConformanceTests {
    /// Never satisfies InductiveTypes with Next == Never.
    /// Compile-time proof: assigning Never.self to a Never.Next.Type variable is
    /// only valid when Never.Next == Never.
    @Test
    func never_satisfiesInductiveTypes_nextIsNever() {
        let next: Never.Next.Type = Never.self
        _ = next
    }

    /// KeyPath satisfies OpticTypes (via extension KeyPath: OpticTypes in OpticTypes.swift).
    /// Compile-time proof via a generic parameter bound.
    @Test
    func keyPath_satisfiesOpticTypes() {
        func check(_: some OpticTypes) {}
        check(\Company.division)
    }

    // isImmediateParent returns true for adjacent pairs.
    // Non-adjacent pairs are a compile error — e.g.:
    //   CompanyDivisionRegionHub.isImmediateParent(of: CompanyDivisionRegionHub.Division.Region.self)
    // fails because Region.Predecessor == Division.Value, not Company.
    @Test
    func isImmediateParent_adjacentPairsReturnTrue() {
        #expect(CompanyDivisionRegionHub.isImmediateParent(of: CompanyDivisionRegionHub.Division.self))
        #expect(CompanyDivisionRegionHub.Division.isImmediateParent(of: CompanyDivisionRegionHub.Division.Region.self))
        #expect(
            CompanyDivisionRegionHub.Division.Region.isImmediateParent(
                of: CompanyDivisionRegionHub.Division.Region.Hub.self
            )
        )
    }
}

// MARK: - Phase 5.2 — Full algebra operator test suite

@Suite("Optic algebra — full operator set")
struct OpticsAlgebraFullTests {
    /// >=~ : root is an ancestor of all descendants (including transitive)
    @Test
    func root_isAncestorOf_allDescendants() {
        #expect(CompanyDivisionRegionHub.self >=~ CompanyDivisionRegionHub.Division.self)
        #expect(CompanyDivisionRegionHub.self >=~ CompanyDivisionRegionHub.Division.Region.self)
        #expect(CompanyDivisionRegionHub.self >=~ CompanyDivisionRegionHub.Division.Region.Hub.self)
    }

    /// >=~ : leaf is NOT an ancestor of its ancestors
    @Test
    func leaf_isNotAncestorOf_ancestors() {
        #expect(!(CompanyDivisionRegionHub.Division.Region.Hub.self >=~ CompanyDivisionRegionHub.self))
        #expect(!(CompanyDivisionRegionHub.Division.Region.Hub.self >=~ CompanyDivisionRegionHub.Division.self))
    }

    /// <=~ : subpath operator
    @Test
    func subpath_operator() {
        #expect(CompanyDivisionRegionHub.Division.Region.Hub.self <=~ CompanyDivisionRegionHub.self)
        #expect(CompanyDivisionRegionHub.Division.Region.self <=~ CompanyDivisionRegionHub.Division.self)
        #expect(!(CompanyDivisionRegionHub.self <=~ CompanyDivisionRegionHub.Division.self))
    }

    /// >~ : strict superpath — excludes reflexive case
    @Test
    func strict_superpath_operator() {
        #expect(CompanyDivisionRegionHub.Division.self >~ CompanyDivisionRegionHub.Division.Region.self)
        #expect(!(CompanyDivisionRegionHub.Division.self >~ CompanyDivisionRegionHub.Division.self))
    }

    /// <~ : strict subpath — excludes reflexive case
    @Test
    func strict_subpath_operator() {
        #expect(CompanyDivisionRegionHub.Division.Region.Hub.self <~ CompanyDivisionRegionHub.Division.self)
        #expect(!(CompanyDivisionRegionHub.Division.self <~ CompanyDivisionRegionHub.Division.self))
    }

    /// ~= : extensional equality — different Swift types, same component sequence
    @Test
    func extensional_equality_differentTypes_samePath() {
        // AlternateDivisionPath.Division and CompanyDivisionRegionHub.Division are distinct types
        // generated from two different @Lens(keyPath:) declarations, both
        // rooted at \Company.division — components = [\Company.division] for each.
        #expect(AlternateDivisionPath.Division.self ~= CompanyDivisionRegionHub.Division.self)
    }

    /// classify — .equal
    @Test
    func classify_equal() {
        #expect(classify(CompanyDivisionRegionHub.Division.self, CompanyDivisionRegionHub.Division.self) == .equal)
    }

    /// classify — .superpath
    @Test
    func classify_superpath() {
        #expect(classify(CompanyDivisionRegionHub.self, CompanyDivisionRegionHub.Division.Region.Hub.self) == .superpath)
        #expect(
            classify(CompanyDivisionRegionHub.Division.self, CompanyDivisionRegionHub.Division.Region.Hub.self) == .superpath
        )
    }

    /// classify — .subpath
    @Test
    func classify_subpath() {
        #expect(
            classify(CompanyDivisionRegionHub.Division.Region.Hub.self, CompanyDivisionRegionHub.Division.self) == .subpath
        )
    }

    /// classify — .unrelated: two siblings from GrandParent that diverge at the first hop
    @Test
    func classify_unrelated_sibling_paths() {
        // ViaBase3.Base3.I and ViaParentInt.Parent1.I share GrandParent as Root but their
        // first components differ (\GrandParent.base3 vs \GrandParent.parent1).
        #expect(classify(ViaBase3.Base3.I.self, ViaParentInt.Parent1.I.self) == .unrelated)
    }
}
