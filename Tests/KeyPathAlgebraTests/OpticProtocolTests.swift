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
    //   CompanyToHub.isImmediateParent(of: CompanyToHub.Division.Region.self)
    // fails because Region.Predecessor == Division.Value, not Company.
    @Test
    func isImmediateParent_adjacentPairsReturnTrue() {
        #expect(CompanyToHub.isImmediateParent(of: CompanyToHub.Division.self))
        #expect(CompanyToHub.Division.isImmediateParent(of: CompanyToHub.Division.Region.self))
        #expect(CompanyToHub.Division.Region.isImmediateParent(of: CompanyToHub.Division.Region.Hub.self))
    }
}

// MARK: - Phase 5.2 — Full algebra operator test suite

@Suite("Optic algebra — full operator set")
struct OpticAlgebraFullTests {
    /// >=~ : root is an ancestor of all descendants (including transitive)
    @Test
    func root_isAncestorOf_allDescendants() {
        #expect(CompanyToHub.self >=~ CompanyToHub.Division.self)
        #expect(CompanyToHub.self >=~ CompanyToHub.Division.Region.self)
        #expect(CompanyToHub.self >=~ CompanyToHub.Division.Region.Hub.self)
    }

    /// >=~ : leaf is NOT an ancestor of its ancestors
    @Test
    func leaf_isNotAncestorOf_ancestors() {
        #expect(!(CompanyToHub.Division.Region.Hub.self >=~ CompanyToHub.self))
        #expect(!(CompanyToHub.Division.Region.Hub.self >=~ CompanyToHub.Division.self))
    }

    /// <=~ : subpath operator
    @Test
    func subpath_operator() {
        #expect(CompanyToHub.Division.Region.Hub.self <=~ CompanyToHub.self)
        #expect(CompanyToHub.Division.Region.self <=~ CompanyToHub.Division.self)
        #expect(!(CompanyToHub.self <=~ CompanyToHub.Division.self))
    }

    /// >~ : strict superpath — excludes reflexive case
    @Test
    func strict_superpath_operator() {
        #expect(CompanyToHub.Division.self >~ CompanyToHub.Division.Region.self)
        #expect(!(CompanyToHub.Division.self >~ CompanyToHub.Division.self))
    }

    /// <~ : strict subpath — excludes reflexive case
    @Test
    func strict_subpath_operator() {
        #expect(CompanyToHub.Division.Region.Hub.self <~ CompanyToHub.Division.self)
        #expect(!(CompanyToHub.Division.self <~ CompanyToHub.Division.self))
    }

    /// ~= : extensional equality — different Swift types, same component sequence
    @Test
    func extensional_equality_differentTypes_samePath() {
        // AlternateDivisionPath.Division and CompanyToHub.Division are distinct types
        // generated from two different @Inductive(rootKeyPath:) declarations, both
        // rooted at \Company.division — components = [\Company.division] for each.
        #expect(AlternateDivisionPath.Division.self ~= CompanyToHub.Division.self)
    }

    /// classify — .equal
    @Test
    func classify_equal() {
        #expect(classify(CompanyToHub.Division.self, CompanyToHub.Division.self) == .equal)
    }

    /// classify — .superpath
    @Test
    func classify_superpath() {
        #expect(classify(CompanyToHub.self, CompanyToHub.Division.Region.Hub.self) == .superpath)
        #expect(classify(CompanyToHub.Division.self, CompanyToHub.Division.Region.Hub.self) == .superpath)
    }

    /// classify — .subpath
    @Test
    func classify_subpath() {
        #expect(classify(CompanyToHub.Division.Region.Hub.self, CompanyToHub.Division.self) == .subpath)
    }

    /// classify — .unrelated: two siblings from GrandParent that diverge at the first hop
    @Test
    func classify_unrelated_sibling_paths() {
        // ViaBase3.Base3.I and ViaParentInt.Parent1.I share GrandParent as Root but their
        // first components differ (\GrandParent.base3 vs \GrandParent.parent1).
        #expect(classify(ViaBase3.Base3.I.self, ViaParentInt.Parent1.I.self) == .unrelated)
    }
}
