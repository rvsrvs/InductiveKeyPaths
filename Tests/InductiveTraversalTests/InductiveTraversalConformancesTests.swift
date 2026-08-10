import InductiveTraversal
import Testing

// MARK: - Test-local fixture types

private struct Member: Sendable, Equatable {
    var name: String
}

private struct Department: Sendable, Equatable {
    var members: [Member]
}

private struct Organisation: Sendable, Equatable {
    var dept: Department
}

/// Zero-size hop-ID token for the `Organisation.dept` writable key-path step (Phase 3).
private enum DeptHop {}

// MARK: - Conformance-check helpers

/// Namespace for compile-only protocol conformance assertions.
private enum ConformanceCheck {
    /// Asserts that `value`'s type conforms to `Traversal<R, V>`.
    ///
    /// Call this with a concrete value; if the type does not conform the call site fails to compile.
    /// The function body is empty — only the type system witness matters.
    static func assertTraversal<R, V, T: Traversal>(_: T) where T.Root == R, T.Value == V {}
}

// MARK: - Phase 3 Judge tests

//
// These tests verify the `Traversal` protocol conformances added in Phase 3.
// Judge 1: `InductiveTraversal.Leaf` can be passed to a `Traversal`-constrained generic.
// Judge 2: `InductiveWritableKeyPath.Leaf` can be passed to a `Traversal`-constrained generic.
// The calls compile only if the respective types conform to `Traversal`.

@Suite("Phase 3 Judge — Traversal protocol conformances")
struct Phase3JudgeTests {
    /// Phase 3 Judge 1: `InductiveTraversal.Leaf: Traversal` — a leaf traversal satisfies a
    /// `Traversal<Department, Member>` generic constraint, and its `forEach` produces correct output.
    @Test
    func traversalLeafConformsToTraversal() {
        let leafPath = InductiveTraversal.Leaf<Department, Member>(step: \.members)
        // Compile-only conformance check — fails to build if Leaf does not conform to Traversal.
        ConformanceCheck.assertTraversal(leafPath)
        // Behavioural check — forEach visits every element.
        let dept = Department(members: [Member(name: "Alice"), Member(name: "Bob")])
        var visited: [Member] = []
        leafPath.forEach(dept) { visited.append($0) }
        #expect(visited == [Member(name: "Alice"), Member(name: "Bob")])
    }

    /// Phase 3 Judge 2: `InductiveWritableKeyPath.Leaf: Traversal` — a lens satisfies a
    /// `Traversal<Organisation, Department>` generic constraint, and its `forEach` produces the
    /// single focused value.
    @Test
    func writableKeyPathLeafConformsToTraversal() {
        let deptLens = InductiveWritableKeyPath.Leaf<Organisation, Department>(
            step: \.dept,
            hopID: PathHopID(DeptHop.self)
        )
        // Compile-only conformance check — fails to build if Leaf does not conform to Traversal.
        ConformanceCheck.assertTraversal(deptLens)
        // Behavioural check — forEach visits the single focused Department.
        let org = Organisation(dept: Department(members: [Member(name: "Alice")]))
        var visited: [Department] = []
        deptLens.forEach(org) { visited.append($0) }
        #expect(visited == [Department(members: [Member(name: "Alice")])])
    }
}

// MARK: - Phase 2 Judge tests

@Suite("Phase 2 Judge — forEach / setAll / over conformances")
struct Phase2JudgeTests {
    /// Judge 1: `InductiveTraversal.Leaf(step:).forEach` visits every element.
    ///
    /// This test verifies `forEach` on `InductiveTraversal.Leaf`, the zero-heap CPS read primitive.
    @Test
    func leafForEachVisitsEachMember() {
        let org = Organisation(dept: Department(members: [Member(name: "Alice"), Member(name: "Bob")]))
        let leafPath = InductiveTraversal.Leaf<Department, Member>(step: \.members)
        var visited: [Member] = []
        leafPath.forEach(org.dept) { visited.append($0) }
        #expect(visited == [Member(name: "Alice"), Member(name: "Bob")])
    }

    /// Judge 2: `InductiveTraversal.Branch(step:tail:).setAll` mutates through the branch.
    ///
    /// This test verifies `setAll` through `InductiveTraversal.Branch` delegates to `Leaf.setAll`.
    @Test
    func branchSetAllMutatesOrg() {
        var org = Organisation(dept: Department(members: [Member(name: "Alice")]))
        let leafPath = InductiveTraversal.Leaf<Department, Member>(step: \.members)
        let branchPath = InductiveTraversal.Branch<Organisation, Department, InductiveTraversal.Leaf<Department, Member>>(
            step: \.dept, tail: leafPath
        )
        let newMembers = [Member(name: "Charlie"), Member(name: "Dana")]
        branchPath.setAll(&org, newMembers)
        #expect(org.dept.members == newMembers)
    }
}
