import InductiveKeyPath
import Testing
@testable import TestFixtures

// MARK: - Visitor dispatch correctness

@Suite("InductiveKeyPathVisitor — dispatch correctness")
struct InductiveKeyPathVisitorDispatchTests {
    /// Visitor for a leaf path: Root = Base1, Value = Int.
    private struct LeafDispatchRecorder: InductiveKeyPathVisitor {
        typealias Root = Base1
        typealias Value = Int
        typealias Result = String

        var visitLeafCallCount = 0
        var visitBranchCallCount = 0

        mutating func visitLeaf(_: InductiveKeyPath.Leaf<Base1, Int>) -> String {
            visitLeafCallCount += 1
            return "leaf"
        }

        mutating func visitBranch<Next, Tail: InductiveKeyPathElement>(
            _: InductiveKeyPath.Branch<Base1, Next, Tail>
        ) -> String where Tail.Root == Next, Tail.Value == Int {
            visitBranchCallCount += 1
            return "branch"
        }
    }

    /// Visitor for a branch path: Root = Parent1, Value = Int.
    private struct BranchDispatchRecorder: InductiveKeyPathVisitor {
        typealias Root = Parent1
        typealias Value = Int
        typealias Result = String

        var visitLeafCallCount = 0
        var visitBranchCallCount = 0

        mutating func visitLeaf(_: InductiveKeyPath.Leaf<Parent1, Int>) -> String {
            visitLeafCallCount += 1
            return "leaf"
        }

        mutating func visitBranch<Next, Tail: InductiveKeyPathElement>(
            _: InductiveKeyPath.Branch<Parent1, Next, Tail>
        ) -> String where Tail.Root == Next, Tail.Value == Int {
            visitBranchCallCount += 1
            return "branch"
        }
    }

    @Test
    func accept_onLeaf_callsVisitLeaf_notVisitBranch() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        var recorder = LeafDispatchRecorder()
        let result = leaf.accept(&recorder)
        #expect(result == "leaf")
        #expect(recorder.visitLeafCallCount == 1)
        #expect(recorder.visitBranchCallCount == 0)
    }

    @Test
    func accept_onBranch_callsVisitBranch_notVisitLeaf() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        )
        var recorder = BranchDispatchRecorder()
        let result = branch.accept(&recorder)
        #expect(result == "branch")
        #expect(recorder.visitLeafCallCount == 0)
        #expect(recorder.visitBranchCallCount == 1)
    }
}

// MARK: - fold/accept equivalence

@Suite("InductiveKeyPathVisitor — fold/accept equivalence")
struct InductiveKeyPathFoldAcceptEquivalenceTests {
    /// A visitor that computes componentKeyPaths — same semantics as the fold closures below.
    private struct ComponentsVisitor: InductiveKeyPathVisitor {
        typealias Root = Parent1
        typealias Value = Int
        typealias Result = [String]

        mutating func visitLeaf(_ leaf: InductiveKeyPath.Leaf<Parent1, Int>) -> [String] {
            leaf.componentKeyPaths
        }

        mutating func visitBranch<Next, Tail: InductiveKeyPathElement>(
            _ branch: InductiveKeyPath.Branch<Parent1, Next, Tail>
        ) -> [String] where Tail.Root == Next, Tail.Value == Int {
            branch.componentKeyPaths
        }
    }

    @Test
    func leaf_acceptAndStructuralFold_produceIdenticalResults() {
        let leaf = InductiveKeyPath.Leaf(step: \Parent1.i, name: "i")
        var visitor = ComponentsVisitor()
        let fromAccept = leaf.accept(&visitor)
        let fromFold = leaf.fold(
            leaf: { $0.componentKeyPaths },
            branch: { $0.componentKeyPaths }
        )
        #expect(fromAccept == fromFold)
        #expect(fromAccept == ["i"])
    }

    @Test
    func branch_acceptAndStructuralFold_produceIdenticalResults() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        )
        var visitor = ComponentsVisitor()
        let fromAccept = branch.accept(&visitor)
        let fromFold = branch.fold(
            leaf: { $0.componentKeyPaths },
            branch: { $0.componentKeyPaths }
        )
        #expect(fromAccept == fromFold)
        #expect(fromAccept == ["base1", "i"])
    }
}

// MARK: - Catamorphism law tests (fold laws)

// Fold laws:
// 1. Identity law: fold(leaf: id, branch: id) == id
//    folding with identity functions returns the componentKeyPaths of self.
// 2. Composition law: fold(f, g) composed with fold(h, k) == fold(f composed h, g composed k)
//    (tested via: fold result equals direct computation on componentKeyPaths)

@Suite("InductiveKeyPath — fold catamorphism laws")
struct InductiveKeyPathFoldCatamorphismLawTests {
    /// Law 1 — Identity: fold identity returns same componentKeyPaths as self.componentKeyPaths.
    @Test
    func foldIdentityLaw_onLeaf() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        let result = leaf.fold(
            leaf: { $0.componentKeyPaths },
            branch: { $0.componentKeyPaths }
        )
        #expect(result == leaf.componentKeyPaths)
    }

    @Test
    func foldIdentityLaw_onBranch() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        )
        let result = branch.fold(
            leaf: { $0.componentKeyPaths },
            branch: { $0.componentKeyPaths }
        )
        #expect(result == branch.componentKeyPaths)
    }

    /// Law 2 — Discriminator consistency: fold result is consistent with match discriminator.
    @Test
    func foldDiscriminatorConsistency_leafFoldOnlyCallsLeafArm() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        var leafArmCalled = false
        var branchArmCalled = false
        leaf.fold(
            leaf: { _ in leafArmCalled = true },
            branch: { _ in branchArmCalled = true }
        )
        #expect(leafArmCalled)
        #expect(!branchArmCalled)
    }

    @Test
    func foldDiscriminatorConsistency_branchFoldOnlyCallsBranchArm() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
        )
        var leafArmCalled = false
        var branchArmCalled = false
        branch.fold(
            leaf: { _ in leafArmCalled = true },
            branch: { _ in branchArmCalled = true }
        )
        #expect(!leafArmCalled)
        #expect(branchArmCalled)
    }

    /// Law 3 — Structural fold and the `accept`/`Visitor` walk agree on componentKeyPaths.
    @Test
    func structuralFoldAndVisitor_agreeOnLeaf() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.s, name: "s")
        let fromStructural = leaf.fold(
            leaf: { $0.componentKeyPaths },
            branch: { $0.componentKeyPaths }
        )
        var visitor = ComponentsLeafVisitor()
        let fromVisitor = leaf.accept(&visitor)
        #expect(fromStructural == fromVisitor)
    }

    @Test
    func structuralFoldAndVisitor_agreeOnBranch() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, name: "base1",
            tail: InductiveKeyPath.Leaf(step: \Base1.s, name: "s")
        )
        let fromStructural = branch.fold(
            leaf: { $0.componentKeyPaths },
            branch: { $0.componentKeyPaths }
        )
        var visitor = ComponentsBranchVisitor()
        let fromVisitor = branch.accept(&visitor)
        #expect(fromStructural == fromVisitor)
    }

    /// Root = Base1 visitor computing componentKeyPaths — for the leaf-path Law 3 case.
    private struct ComponentsLeafVisitor: InductiveKeyPathVisitor {
        typealias Root = Base1
        typealias Value = String
        typealias Result = [String]

        mutating func visitLeaf(_ leaf: InductiveKeyPath.Leaf<Base1, String>) -> [String] {
            leaf.componentKeyPaths
        }

        mutating func visitBranch<Next, Tail: InductiveKeyPathElement>(
            _ branch: InductiveKeyPath.Branch<Base1, Next, Tail>
        ) -> [String] where Tail.Root == Next, Tail.Value == String {
            branch.componentKeyPaths
        }
    }

    /// Root = Parent1 visitor computing componentKeyPaths — for the branch-path Law 3 case.
    private struct ComponentsBranchVisitor: InductiveKeyPathVisitor {
        typealias Root = Parent1
        typealias Value = String
        typealias Result = [String]

        mutating func visitLeaf(_ leaf: InductiveKeyPath.Leaf<Parent1, String>) -> [String] {
            leaf.componentKeyPaths
        }

        mutating func visitBranch<Next, Tail: InductiveKeyPathElement>(
            _ branch: InductiveKeyPath.Branch<Parent1, Next, Tail>
        ) -> [String] where Tail.Root == Next, Tail.Value == String {
            branch.componentKeyPaths
        }
    }
}
