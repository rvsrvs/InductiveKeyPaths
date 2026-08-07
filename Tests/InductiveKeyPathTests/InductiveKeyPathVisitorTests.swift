import InductiveKeyPath
import Testing
import TypeFamilies
@testable import TestFixtures

// MARK: - Visitor dispatch correctness

// Phase 3: `name: StaticString` replaced by `hopID: PathHopID`. `componentKeyPaths` (string-based)
// fold closures replaced by `components.isPrefixOf`-based checks.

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
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        var recorder = LeafDispatchRecorder()
        let result = leaf.accept(&recorder)
        #expect(result == "leaf")
        #expect(recorder.visitLeafCallCount == 1)
        #expect(recorder.visitBranchCallCount == 0)
    }

    @Test
    func accept_onBranch_callsVisitBranch_notVisitLeaf() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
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
    /// A visitor that returns whether the path components are a prefix of themselves.
    private struct SelfPrefixVisitor: InductiveKeyPathVisitor {
        typealias Root = Parent1
        typealias Value = Int
        typealias Result = Bool

        mutating func visitLeaf(_ leaf: InductiveKeyPath.Leaf<Parent1, Int>) -> Bool {
            leaf.components.isPrefixOf(leaf.components)
        }

        mutating func visitBranch<Next, Tail: InductiveKeyPathElement>(
            _ branch: InductiveKeyPath.Branch<Parent1, Next, Tail>
        ) -> Bool where Tail.Root == Next, Tail.Value == Int {
            branch.components.isPrefixOf(branch.components)
        }
    }

    @Test
    func leaf_acceptAndStructuralFold_produceIdenticalResults() {
        let leaf = InductiveKeyPath.Leaf(step: \Parent1.i, hopID: PathHopID(Parent1.IHop.self))
        var visitor = SelfPrefixVisitor()
        let fromAccept = leaf.accept(&visitor)
        let fromFold = leaf.fold(
            leaf: { $0.components.isPrefixOf($0.components) },
            branch: { $0.components.isPrefixOf($0.components) }
        )
        #expect(fromAccept == fromFold)
        #expect(fromAccept)
    }

    @Test
    func branch_acceptAndStructuralFold_produceIdenticalResults() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        )
        var visitor = SelfPrefixVisitor()
        let fromAccept = branch.accept(&visitor)
        let fromFold = branch.fold(
            leaf: { $0.components.isPrefixOf($0.components) },
            branch: { $0.components.isPrefixOf($0.components) }
        )
        #expect(fromAccept == fromFold)
        #expect(fromAccept)
    }
}

// MARK: - Catamorphism law tests (fold laws)

@Suite("InductiveKeyPath — fold catamorphism laws")
struct InductiveKeyPathFoldCatamorphismLawTests {
    /// Law 1 — Identity: fold result is reflexively consistent.
    @Test
    func foldIdentityLaw_onLeaf() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        let result = leaf.fold(
            leaf: { $0.components.isPrefixOf($0.components) },
            branch: { $0.components.isPrefixOf($0.components) }
        )
        #expect(result)
    }

    @Test
    func foldIdentityLaw_onBranch() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        )
        let result = branch.fold(
            leaf: { $0.components.isPrefixOf($0.components) },
            branch: { $0.components.isPrefixOf($0.components) }
        )
        #expect(result)
    }

    /// Law 2 — Discriminator consistency: fold result is consistent with match discriminator.
    @Test
    func foldDiscriminatorConsistency_leafFoldOnlyCallsLeafArm() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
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
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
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

    /// Law 3 — Structural fold and the `accept`/`Visitor` walk agree.
    @Test
    func structuralFoldAndVisitor_agreeOnLeaf() {
        let leaf = InductiveKeyPath.Leaf(step: \Base1.s, hopID: PathHopID(Base1.SHop.self))
        let fromStructural = leaf.fold(
            leaf: { $0.components.isPrefixOf($0.components) },
            branch: { $0.components.isPrefixOf($0.components) }
        )
        var visitor = ComponentsLeafVisitor()
        let fromVisitor = leaf.accept(&visitor)
        #expect(fromStructural == fromVisitor)
    }

    @Test
    func structuralFoldAndVisitor_agreeOnBranch() {
        let branch = InductiveKeyPath.Branch(
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.s, hopID: PathHopID(Base1.SHop.self))
        )
        let fromStructural = branch.fold(
            leaf: { $0.components.isPrefixOf($0.components) },
            branch: { $0.components.isPrefixOf($0.components) }
        )
        var visitor = ComponentsBranchVisitor()
        let fromVisitor = branch.accept(&visitor)
        #expect(fromStructural == fromVisitor)
    }

    /// Root = Base1 visitor — for the leaf-path Law 3 case.
    private struct ComponentsLeafVisitor: InductiveKeyPathVisitor {
        typealias Root = Base1
        typealias Value = String
        typealias Result = Bool

        mutating func visitLeaf(_ leaf: InductiveKeyPath.Leaf<Base1, String>) -> Bool {
            leaf.components.isPrefixOf(leaf.components)
        }

        mutating func visitBranch<Next, Tail: InductiveKeyPathElement>(
            _ branch: InductiveKeyPath.Branch<Base1, Next, Tail>
        ) -> Bool where Tail.Root == Next, Tail.Value == String {
            branch.components.isPrefixOf(branch.components)
        }
    }

    /// Root = Parent1 visitor — for the branch-path Law 3 case.
    private struct ComponentsBranchVisitor: InductiveKeyPathVisitor {
        typealias Root = Parent1
        typealias Value = String
        typealias Result = Bool

        mutating func visitLeaf(_ leaf: InductiveKeyPath.Leaf<Parent1, String>) -> Bool {
            leaf.components.isPrefixOf(leaf.components)
        }

        mutating func visitBranch<Next, Tail: InductiveKeyPathElement>(
            _ branch: InductiveKeyPath.Branch<Parent1, Next, Tail>
        ) -> Bool where Tail.Root == Next, Tail.Value == String {
            branch.components.isPrefixOf(branch.components)
        }
    }
}
