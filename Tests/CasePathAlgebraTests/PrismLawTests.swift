import CasePathAlgebra
import ExampleModels
import Foundation
import TestFixtures
import Testing

// MARK: - Prism laws Q1–Q8

// Q1: preview(root) non-nil for a matching case, and review(v) produces the matching case
// Q2: preview(review(value)) == .some(value)
// Q3: preview returns nil for non-matching cases
// Q4: for all v, preview(review(v)) == .some(v)  (review always produces a matchable root)
// Q5–Q8: multi-hop branch laws (2-hop and 3-hop)

@Suite("Prism laws Q1–Q4 — @Prism generated preview/review")
struct PrismLawQ1Q4Tests {
    // MARK: Q1 — matching: preview(root) non-nil and review(v) reproduces the matching case

    @Test
    func q1_networkError_timeout() {
        // NetworkError is not Equatable; verify via preview(review(v)) round-trip.
        let path = NetworkError.TimeoutPath.value
        let root = NetworkError.timeout(.seconds(30))
        guard let value = path.preview(root) else {
            Issue.record("Expected preview to succeed for .timeout(.seconds(30))")
            return
        }
        guard let roundTripped = path.preview(path.review(value)) else {
            Issue.record("Q1: preview(review(v)) returned nil — review did not produce a matching root")
            return
        }
        #expect(roundTripped == value)
    }

    @Test
    func q1_networkError_notFound() {
        let path = NetworkError.NotFoundPath.value
        guard let url = URL(string: "https://example.com") else {
            Issue.record("Failed to construct URL")
            return
        }
        let root = NetworkError.notFound(url)
        guard let value = path.preview(root) else {
            Issue.record("Expected preview to succeed for .notFound(url)")
            return
        }
        guard case let .notFound(rebuilt) = path.review(value) else {
            Issue.record("Q1: review returned wrong case — expected .notFound")
            return
        }
        #expect(rebuilt == value)
    }

    @Test
    func q1_networkError_serverError() {
        let path = NetworkError.ServerErrorPath.value
        let root = NetworkError.serverError(500, "Internal Server Error")
        guard let pair = path.preview(root) else {
            Issue.record("Expected preview to succeed for .serverError(500, ...)")
            return
        }
        guard case let .serverError(code, msg) = path.review(pair) else {
            Issue.record("Q1: review returned wrong case — expected .serverError")
            return
        }
        #expect(code == pair.0)
        #expect(msg == pair.1)
    }

    @Test
    func q1_orgUnit_contractor() {
        let path = OrgUnit.ContractorPath.value
        let root = OrgUnit.contractor("Alice")
        guard let value = path.preview(root) else {
            Issue.record("Expected preview to succeed for .contractor(\"Alice\")")
            return
        }
        guard case let .contractor(rebuilt) = path.review(value) else {
            Issue.record("Q1: review returned wrong case — expected .contractor")
            return
        }
        #expect(rebuilt == value)
    }

    @Test
    func q1_orgUnit_inactive() {
        let path = OrgUnit.InactivePath.value
        guard path.preview(.inactive) != nil else {
            Issue.record("Expected preview to succeed for .inactive")
            return
        }
        guard case .inactive = path.review(()) else {
            Issue.record("Q1: review returned wrong case — expected .inactive")
            return
        }
    }

    @Test
    func q1_leaf1_x() {
        let path = Leaf1.XPath.value
        let root = Leaf1.x(42)
        guard let value = path.preview(root) else {
            Issue.record("Expected preview to succeed for .x(42)")
            return
        }
        #expect(path.review(value) == root)
    }

    @Test
    func q1_leaf1_y() {
        let path = Leaf1.YPath.value
        let root = Leaf1.y("hello")
        guard let value = path.preview(root) else {
            Issue.record("Expected preview to succeed for .y(\"hello\")")
            return
        }
        #expect(path.review(value) == root)
    }

    @Test
    func q1_leaf1_empty() {
        let path = Leaf1.EmptyPath.value
        let root = Leaf1.empty
        guard let value = path.preview(root) else {
            Issue.record("Expected preview to succeed for .empty")
            return
        }
        #expect(path.review(value) == root)
    }

    // MARK: Q2 — preview(review(v)) == .some(v)

    @Test
    func q2_networkError_timeout() {
        let path = NetworkError.TimeoutPath.value
        let value: Duration = .seconds(10)
        #expect(path.preview(path.review(value)) == value)
    }

    @Test
    func q2_networkError_serverError() {
        let path = NetworkError.ServerErrorPath.value
        let value = (404, "Not Found")
        let result = path.preview(path.review(value))
        #expect(result?.0 == value.0)
        #expect(result?.1 == value.1)
    }

    @Test
    func q2_orgUnit_contractor() {
        let path = OrgUnit.ContractorPath.value
        #expect(path.preview(path.review("Bob")) == "Bob")
    }

    @Test
    func q2_orgUnit_inactive() {
        let path = OrgUnit.InactivePath.value
        #expect(path.preview(path.review(())) != nil)
    }

    @Test
    func q2_leaf1_x() {
        let path = Leaf1.XPath.value
        #expect(path.preview(path.review(99)) == 99)
    }

    @Test
    func q2_leaf2_a() {
        let path = Leaf2.APath.value
        #expect(path.preview(path.review(3.14)) == 3.14)
    }

    // MARK: Q3 — preview returns nil for non-matching cases

    @Test
    func q3_networkError_timeout_wrongCase() {
        let path = NetworkError.TimeoutPath.value
        guard let url = URL(string: "https://example.com") else {
            Issue.record("Failed to construct URL")
            return
        }
        #expect(path.preview(.notFound(url)) == nil)
    }

    @Test
    func q3_networkError_serverError_wrongCase() {
        #expect(NetworkError.ServerErrorPath.value.preview(.timeout(.seconds(5))) == nil)
    }

    @Test
    func q3_orgUnit_wrongCases() {
        #expect(OrgUnit.ContractorPath.value.preview(.inactive) == nil)
        #expect(OrgUnit.InactivePath.value.preview(.contractor("Alice")) == nil)
    }

    @Test
    func q3_leaf1_wrongCases() {
        #expect(Leaf1.XPath.value.preview(.y("hello")) == nil)
        #expect(Leaf1.XPath.value.preview(.empty) == nil)
        #expect(Leaf2.APath.value.preview(.b(true)) == nil)
    }

    // MARK: Q4 — for all v, preview(review(v)) == .some(v)

    @Test
    func q4_networkError_timeout_allSampleValues() {
        let path = NetworkError.TimeoutPath.value
        let samples: [Duration] = [.seconds(1), .seconds(30), .milliseconds(500)]
        for v in samples {
            #expect(path.preview(path.review(v)) == v)
        }
    }

    @Test
    func q4_orgUnit_contractor_allSampleValues() {
        let path = OrgUnit.ContractorPath.value
        for v in ["Alice", "Bob", "Carol"] {
            #expect(path.preview(path.review(v)) == v)
        }
    }

    @Test
    func q4_leaf1_x_allSampleValues() {
        let path = Leaf1.XPath.value
        for v in [0, 1, -1, 100, Int.max] {
            #expect(path.preview(path.review(v)) == v)
        }
    }

    @Test
    func q4_leaf2_b_allSampleValues() {
        let path = Leaf2.BPath.value
        for v in [true, false] {
            #expect(path.preview(path.review(v)) == v)
        }
    }
}

// MARK: - Prism laws Q5–Q8 — multi-hop branch paths (2-hop and 3-hop)

// Fixture types from Tests/TestFixtures/CasePathFixtures.swift:
//   Root1 .branch → Branch1 (1 hop)
//   Root1 .branch → Branch1 .left → Leaf1 (2 hops)
//   Root1 .branch → Branch1 .left → Leaf1 .x → Int (3 hops)

@Suite("Prism laws Q5–Q8 — multi-hop branch preview/review")
struct PrismLawMultiHopTests {
    // MARK: - Shared path builders

    private static var twoHopLeftPath: some InductiveCasePathElement<Root1, Leaf1> {
        InductiveCasePath.Branch(
            casePath: \Root1.Cases.branch,
            hopID: PathHopID(Root1.BranchHop.self),
            prismWitness: AnyPrismWitness(Root1._BranchPrism.self),
            tail: InductiveCasePath.Leaf(
                casePath: \Branch1.Cases.left,
                hopID: PathHopID(Branch1.LeftHop.self),
                prismWitness: AnyPrismWitness(Branch1._LeftPrism.self)
            )
        )
    }

    private static var threeHopXPath: some InductiveCasePathElement<Root1, Int> {
        InductiveCasePath.Branch(
            casePath: \Root1.Cases.branch,
            hopID: PathHopID(Root1.BranchHop.self),
            prismWitness: AnyPrismWitness(Root1._BranchPrism.self),
            tail: InductiveCasePath.Branch(
                casePath: \Branch1.Cases.left,
                hopID: PathHopID(Branch1.LeftHop.self),
                prismWitness: AnyPrismWitness(Branch1._LeftPrism.self),
                tail: InductiveCasePath.Leaf(
                    casePath: \Leaf1.Cases.x,
                    hopID: PathHopID(Leaf1.XHop.self),
                    prismWitness: AnyPrismWitness(Leaf1._XPrism.self)
                )
            )
        )
    }

    // MARK: Q5 — 2-hop: preview(review(v)) == .some(v)

    @Test
    func q5_twoHop_branch1_left_preview_review() {
        let path = Self.twoHopLeftPath
        #expect(path.preview(path.review(.x(7))) == .x(7))
    }

    @Test
    func q5_twoHop_branch1_right_preview_review() {
        // 2-hop: Root1 .branch → Branch1 .right → Leaf2
        let path = InductiveCasePath.Branch(
            casePath: \Root1.Cases.branch,
            hopID: PathHopID(Root1.BranchHop.self),
            prismWitness: AnyPrismWitness(Root1._BranchPrism.self),
            tail: InductiveCasePath.Leaf(
                casePath: \Branch1.Cases.right,
                hopID: PathHopID(Branch1.RightHop.self),
                prismWitness: AnyPrismWitness(Branch1._RightPrism.self)
            )
        )
        let value = Leaf2.a(2.71)
        #expect(path.preview(path.review(value)) == value)
    }

    // MARK: Q6 — 2-hop: review(preview(root)) == root for matching case

    @Test
    func q6_twoHop_matchingCase_roundTrip() {
        let path = Self.twoHopLeftPath
        let root = Root1.branch(.left(.x(5)))
        guard let value = path.preview(root) else {
            Issue.record("Expected 2-hop preview to succeed for Root1.branch(.left(.x(5)))")
            return
        }
        #expect(path.review(value) == root)
    }

    @Test
    func q6_twoHop_nonMatchingCase_returnsNil() {
        let path = Self.twoHopLeftPath
        #expect(path.preview(.direct(0)) == nil)
        #expect(path.preview(.branch(.top)) == nil)
    }

    // MARK: Q7 — 3-hop: preview(review(v)) == .some(v)

    @Test
    func q7_threeHop_preview_review() {
        let path = Self.threeHopXPath
        #expect(path.preview(path.review(13)) == 13)
    }

    // MARK: Q8 — 3-hop: review(preview(root)) == root for matching case

    @Test
    func q8_threeHop_matchingCase_roundTrip() {
        let path = Self.threeHopXPath
        let root = Root1.branch(.left(.x(21)))
        guard let value = path.preview(root) else {
            Issue.record("Expected 3-hop preview to succeed for Root1.branch(.left(.x(21)))")
            return
        }
        #expect(path.review(value) == root)
    }

    @Test
    func q8_threeHop_nonMatchingCase_returnsNil() {
        let path = Self.threeHopXPath
        #expect(path.preview(.unit) == nil)
        #expect(path.preview(.branch(.top)) == nil)
        #expect(path.preview(.branch(.left(.y("z")))) == nil)
    }
}
