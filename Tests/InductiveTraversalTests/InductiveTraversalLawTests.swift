import InductiveTraversal
import Testing

// MARK: - Test fixture types

private struct Member: Sendable, Equatable {
    var score: Int
}

private struct Department: Sendable, Equatable {
    var members: [Member]
}

private struct Organisation: Sendable, Equatable {
    var dept: Department
}

// MARK: - Traversal law tests (T1–T4)

@Suite("InductiveTraversal laws — T1–T4")
struct InductiveTraversalLawTests {
    // MARK: Capture helper

    /// Collects every `Value` element into an array using `forEach`.
    ///
    /// `getAll` is intentionally absent from `TraversalOperations` — it heap-allocates and violates
    /// the stack-only invariant. Law tests capture via this helper instead.
    private func capture<Root, Value, T: MutableTraversalOperations>(
        _ path: T,
        _ root: Root
    ) -> [Value] where T.Root == Root, T.Value == Value {
        var vs: [Value] = []
        path.forEach(root) { vs.append($0) }
        return vs
    }

    /// Leaf path: Department → [Member]
    private let leafPath = InductiveTraversal.Leaf<Department, Member>(step: \.members)

    /// Branch path: Organisation → Department → [Member]
    private let branchPath = InductiveTraversal.Branch<
        Organisation,
        Department,
        InductiveTraversal.Leaf<Department, Member>
    >(step: \.dept, tail: InductiveTraversal.Leaf(step: \.members))

    // MARK: T1 — setAll(root, capture(root)) == capture(root)

    /// T1: `capture(setAll(root, capture(root))) == capture(root)`
    ///
    /// Setting every focus back to the values already there produces no observable change
    /// when `capture` is re-run on the mutated root.
    @Test
    func t1_setAllCaptureIsIdentityOnFoci() {
        // Leaf
        var dept = Department(members: [Member(score: 1), Member(score: 2)])
        let original = capture(leafPath, dept)
        leafPath.setAll(&dept, original)
        #expect(capture(leafPath, dept) == original)

        // Branch
        var org = Organisation(dept: Department(members: [Member(score: 10), Member(score: 20)]))
        let originalBranch = capture(branchPath, org)
        branchPath.setAll(&org, originalBranch)
        #expect(capture(branchPath, org) == originalBranch)
    }

    // MARK: T2 — setAll is idempotent

    /// T2: `setAll(setAll(root, vs), vs) == setAll(root, vs)`
    ///
    /// Applying `setAll` twice with the same values is idempotent.
    @Test
    func t2_setAllIsIdempotent() {
        let values = [Member(score: 3), Member(score: 7)]

        // Leaf
        var dept1 = Department(members: [Member(score: 0)])
        var dept2 = Department(members: [Member(score: 0)])
        leafPath.setAll(&dept1, values)
        leafPath.setAll(&dept2, values)
        leafPath.setAll(&dept2, values) // applied twice
        #expect(dept1 == dept2)

        // Branch
        let branchValues = [Member(score: 100), Member(score: 200)]
        var org1 = Organisation(dept: Department(members: []))
        var org2 = Organisation(dept: Department(members: []))
        branchPath.setAll(&org1, branchValues)
        branchPath.setAll(&org2, branchValues)
        branchPath.setAll(&org2, branchValues) // applied twice
        #expect(org1 == org2)
    }

    // MARK: T3 — cardinality preserved

    /// T3: `capture(setAll(root, values)).count == values.count`
    ///
    /// After `setAll` with `values`, `capture` returns exactly `values.count` elements.
    @Test
    func t3_cardinalityPreserved() {
        let values = [Member(score: 5), Member(score: 6), Member(score: 7)]

        // Leaf
        var dept = Department(members: [Member(score: 0)])
        leafPath.setAll(&dept, values)
        #expect(capture(leafPath, dept).count == values.count)

        // Branch
        var org = Organisation(dept: Department(members: []))
        branchPath.setAll(&org, values)
        #expect(capture(branchPath, org).count == values.count)
    }

    // MARK: T4 — setAll roundtrip

    /// T4: `capture(setAll(root, values)) == values`
    ///
    /// `setAll` followed by `capture` recovers exactly the supplied values.
    @Test
    func t4_setAllRoundTrip() {
        let values = [Member(score: 42), Member(score: 99)]

        // Leaf
        var dept = Department(members: [Member(score: 0)])
        leafPath.setAll(&dept, values)
        #expect(capture(leafPath, dept) == values)

        // Branch
        var org = Organisation(dept: Department(members: []))
        branchPath.setAll(&org, values)
        #expect(capture(branchPath, org) == values)
    }

    // MARK: over

    /// `over` applies `f` in place to every element in the focused array.
    @Test
    func over_mutatesInPlace() {
        // Leaf
        var dept = Department(members: [Member(score: 1), Member(score: 2), Member(score: 3)])
        leafPath.over(&dept) { $0.score *= 2 }
        #expect(capture(leafPath, dept) == [Member(score: 2), Member(score: 4), Member(score: 6)])

        // Branch
        var org = Organisation(dept: Department(members: [Member(score: 10), Member(score: 20)]))
        branchPath.over(&org) { $0.score += 5 }
        #expect(capture(branchPath, org) == [Member(score: 15), Member(score: 25)])
    }
}
