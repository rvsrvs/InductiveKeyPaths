import CasePathAlgebra
import ExampleModels
import Foundation
import KeyPathAlgebra
import Testing

// MARK: - Group 1: AnyCasePath round-trip laws

@Suite("AnyCasePath round-trip laws")
struct AnyCasePathRoundTripTests {
    // Law 1 (extract-embed): extract(from: embed(v)) == v
    // Law 2 (embed-extract): when extract returns v, embed(v) matches the original case

    @Test
    func timeout_law1() {
        let path = NetworkError.allCasePaths.timeout
        let value: Duration = .seconds(30)
        #expect(path.extract(from: path.embed(value)) == value)
    }

    @Test
    func timeout_law2() {
        let path = NetworkError.allCasePaths.timeout
        let root = NetworkError.timeout(.seconds(30))
        guard let value = path.extract(from: root) else {
            Issue.record("extract returned nil for matching case")
            return
        }
        guard case let .timeout(d) = path.embed(value) else {
            Issue.record("embed returned wrong case")
            return
        }
        #expect(d == value)
    }

    @Test
    func timeout_wrongCase_returnsNil() {
        let path = NetworkError.allCasePaths.timeout
        #expect(path.extract(from: .serverError(503, "Unavailable")) == nil)
    }

    @Test
    func notFound_law1() {
        let path = NetworkError.allCasePaths.notFound
        guard let value = URL(string: "https://example.com") else {
            Issue.record("Failed to construct URL")
            return
        }
        #expect(path.extract(from: path.embed(value)) == value)
    }

    @Test
    func notFound_law2() {
        let path = NetworkError.allCasePaths.notFound
        guard let url = URL(string: "https://example.com") else {
            Issue.record("Failed to construct URL")
            return
        }
        let root = NetworkError.notFound(url)
        guard let value = path.extract(from: root) else {
            Issue.record("extract returned nil for matching case")
            return
        }
        guard case let .notFound(u) = path.embed(value) else {
            Issue.record("embed returned wrong case")
            return
        }
        #expect(u == value)
    }

    @Test
    func notFound_wrongCase_returnsNil() {
        let path = NetworkError.allCasePaths.notFound
        #expect(path.extract(from: .timeout(.seconds(10))) == nil)
    }

    @Test
    func serverError_law1() {
        let path = NetworkError.allCasePaths.serverError
        let value = (500, "Internal Server Error")
        let extracted = path.extract(from: path.embed(value))
        #expect(extracted?.0 == value.0)
        #expect(extracted?.1 == value.1)
    }

    @Test
    func serverError_wrongCase_returnsNil() {
        let path = NetworkError.allCasePaths.serverError
        #expect(path.extract(from: .timeout(.seconds(10))) == nil)
    }

    @Test
    func division_law1() {
        let path = OrgUnit.allCasePaths.division
        let div = ExampleModels.Division(
            name: "Engineering",
            region: ExampleModels.Region(
                name: "EMEA",
                hub: ExampleModels.Hub(
                    city: "London",
                    department: ExampleModels.Department(
                        name: "Infra",
                        team: ExampleModels.Team(name: "Platform", headcount: 10)
                    )
                )
            )
        )
        guard let extracted = path.extract(from: path.embed(div)) else {
            Issue.record("extract returned nil after embed")
            return
        }
        #expect(extracted.name == div.name)
    }

    @Test
    func contractor_law1() {
        let path = OrgUnit.allCasePaths.contractor
        let value = "Consulting Corp"
        #expect(path.extract(from: path.embed(value)) == value)
    }

    @Test
    func inactive_law1() {
        let path = OrgUnit.allCasePaths.inactive
        #expect(path.extract(from: path.embed(())) != nil)
    }

    @Test
    func inactive_wrongCase_returnsNil() {
        let path = OrgUnit.allCasePaths.inactive
        #expect(path.extract(from: .contractor("Alice")) == nil)
    }

    @Test
    func division_wrongCase_returnsNil() {
        let path = OrgUnit.allCasePaths.division
        #expect(path.extract(from: .contractor("Alice")) == nil)
    }
}

// MARK: - Group 2: CasePathable subscript API

@Suite("CasePathable subscript API")
struct CasePathableSubscriptTests {
    @Test
    func extract_subscript_matchingCase() {
        let err = NetworkError.timeout(.seconds(30))
        #expect(err[case: \NetworkError.Cases.timeout] == .seconds(30))
    }

    @Test
    func extract_subscript_nonMatchingCase() {
        guard let url = URL(string: "https://example.com") else {
            Issue.record("Failed to construct URL")
            return
        }
        let err = NetworkError.notFound(url)
        #expect(err[case: \NetworkError.Cases.timeout] == nil)
    }

    @Test
    func is_matchingCase() {
        let err = NetworkError.timeout(.seconds(30))
        #expect(err.is(\NetworkError.Cases.timeout) == true)
    }

    @Test
    func is_nonMatchingCase() {
        let err = NetworkError.timeout(.seconds(30))
        #expect(err.is(\NetworkError.Cases.notFound) == false)
    }

    @Test
    func patternMatch_in_switch() {
        let err = NetworkError.timeout(.seconds(30))
        var matched = false
        switch err {
            case \NetworkError.Cases.timeout:
                matched = true
            default:
                break
        }
        #expect(matched)
    }

    @Test
    func voidCase_isTrue() {
        let unit = OrgUnit.inactive
        #expect(unit.is(\OrgUnit.Cases.inactive) == true)
    }

    @Test
    func voidCase_extract_returnsUnit() {
        let unit = OrgUnit.inactive
        #expect(unit[case: \OrgUnit.Cases.inactive] != nil)
    }

    @Test
    func voidCase_wrongCase_returnsNil() {
        let unit = OrgUnit.contractor("Alice")
        #expect(unit[case: \OrgUnit.Cases.inactive] == nil)
    }
}

// MARK: - Group 3: PrismTypes static API

@Suite("PrismTypes static API")
struct PrismTypesStaticTests {
    @Test
    func extract_matchingCase() {
        let err = NetworkError.timeout(.seconds(30))
        #expect(NetworkError.Prisms.TimeoutNode.extract(from: err) == .seconds(30))
    }

    @Test
    func extract_nonMatchingCase() {
        let err = NetworkError.timeout(.seconds(30))
        #expect(NetworkError.Prisms.NotFoundNode.extract(from: err) == nil)
    }

    @Test
    func embed_producesCorrectCase() {
        let embedded = NetworkError.Prisms.TimeoutNode.embed(.seconds(30))
        guard case let .timeout(d) = embedded else {
            Issue.record("embed returned wrong case")
            return
        }
        #expect(d == .seconds(30))
    }

    @Test
    func components_count_isOne() {
        #expect(NetworkError.Prisms.TimeoutNode.components.count == 1)
        #expect(NetworkError.Prisms.NotFoundNode.components.count == 1)
        #expect(OrgUnit.Prisms.InactiveNode.components.count == 1)
    }
}

// MARK: - Group 4: Pure-prism path algebra

@Suite("Pure-prism path algebra")
struct PrismAlgebraTests {
    @Test
    func reflexive() {
        #expect(NetworkError.Prisms.TimeoutNode.self >=~ NetworkError.Prisms.TimeoutNode.self)
        #expect(NetworkError.Prisms.TimeoutNode.self <=~ NetworkError.Prisms.TimeoutNode.self)
    }

    @Test
    func strict_operators_exclude_equal() {
        #expect(!(NetworkError.Prisms.TimeoutNode.self >~ NetworkError.Prisms.TimeoutNode.self))
        #expect(!(NetworkError.Prisms.TimeoutNode.self <~ NetworkError.Prisms.TimeoutNode.self))
    }

    @Test
    func classify_equal() {
        #expect(classify(NetworkError.Prisms.TimeoutNode.self, NetworkError.Prisms.TimeoutNode.self) == .equal)
    }

    @Test
    func classify_unrelated_differentCasesOfSameEnum() {
        #expect(classify(NetworkError.Prisms.TimeoutNode.self, NetworkError.Prisms.NotFoundNode.self) == .unrelated)
    }

    @Test
    func classify_unrelated_differentCasesOfOrgUnit() {
        #expect(classify(OrgUnit.Prisms.ContractorNode.self, OrgUnit.Prisms.InactiveNode.self) == .unrelated)
    }

    @Test
    func extensionalEquality_reflexive() {
        #expect(NetworkError.Prisms.TimeoutNode.self ~= NetworkError.Prisms.TimeoutNode.self)
    }
}

// MARK: - Group 5: Compile-time adjacency (isImmediateParent)

//
// isImmediateParent requires two PrismTypes nodes where the child's Predecessor
// equals the parent's Value — i.e., a hierarchical enum (an enum case whose
// associated value is itself a CasePathable enum). At Phase 7 all PrismTypes
// nodes are depth-1 from their root enum (Predecessor == Root == NetworkError
// or OrgUnit). Multi-hop prism hierarchies will be introduced in Plan 2 when
// the @Prism macro generates nested conformances. The isImmediateParent API
// itself is already correct for PrismTypes via the OpticPathTypes extension.
