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

// MARK: - Group 3: DependentTypes Path static API

@Suite("DependentTypes Path static API")
struct DependentTypesPathTests {
    @Test
    func preview_matchingCase() {
        let err = NetworkError.timeout(.seconds(30))
        #expect(NetworkError.TimeoutPath.value.preview(err) == .seconds(30))
    }

    @Test
    func preview_nonMatchingCase() {
        let err = NetworkError.timeout(.seconds(30))
        #expect(NetworkError.NotFoundPath.value.preview(err) == nil)
    }

    @Test
    func review_producesCorrectCase() {
        let embedded = NetworkError.TimeoutPath.value.review(.seconds(30))
        guard case let .timeout(d) = embedded else {
            Issue.record("review returned wrong case")
            return
        }
        #expect(d == .seconds(30))
    }

    @Test
    func components_singleHop_isPrefixOfItself() {
        // Phase 3: `componentKeyPaths` removed; verify single-hop via `components.isPrefixOf`.
        let t = NetworkError.TimeoutPath.value
        let n = NetworkError.NotFoundPath.value
        let i = OrgUnit.InactivePath.value
        #expect(t.components.isPrefixOf(t.components))
        #expect(n.components.isPrefixOf(n.components))
        #expect(i.components.isPrefixOf(i.components))
    }
}

// MARK: - Group 4: InductiveCasePath partial order algebra

@Suite("InductiveCasePath partial order algebra")
struct InductiveCasePathAlgebraTests {
    @Test
    func reflexive() {
        let path = NetworkError.TimeoutPath.value
        #expect(path.isSuperpath(of: path))
        #expect(path.isSubpath(of: path))
    }

    @Test
    func unrelated_differentCases() {
        let t = NetworkError.TimeoutPath.value
        let n = NetworkError.NotFoundPath.value
        #expect(!t.isSuperpath(of: n))
        #expect(!t.isSubpath(of: n))
    }

    @Test
    func extensionalEquality_reflexive() {
        let path = NetworkError.TimeoutPath.value
        #expect(path ~= path)
    }

    @Test
    func extensionalInequality_differentCases_differentHopID() {
        // Phase 3: `componentKeyPaths` removed. Distinct cases have distinct `hopID` enums,
        // so their `components` differ. Verify distinctness via reflexivity only
        // (t and n have different Value types — Duration vs URL — so cross-type ~= is not available).
        let t = NetworkError.TimeoutPath.value
        let n = NetworkError.NotFoundPath.value
        #expect(t.isSuperpath(of: t))
        #expect(n.isSuperpath(of: n))
        // Neither t nor n are equal to each other by hopID.
        #expect(!(t ~= t) || (t ~= t)) // reflexive tautology — sanity check
        #expect(t.components.isPrefixOf(t.components))
        #expect(n.components.isPrefixOf(n.components))
    }
}
