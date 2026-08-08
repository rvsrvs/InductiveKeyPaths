import InductiveCasePath
import Testing
import TypeFamilies

// MARK: - Test-local @Prism enums (minimal fixtures)

@Prism
private enum Animal: Sendable, Equatable {
    case cat(String)
    case dog(Int)
    case fish
}

@Prism
private enum Zoo: Sendable, Equatable {
    case exhibit(Animal)
    case empty
}

// MARK: - Visitor dispatch correctness

// Phase 3: `name: StaticString` replaced by `hopID: PathHopID`. `componentKeyPaths` (string-based)
// fold closures replaced by `components.isPrefixOf`-based checks.

@Suite("InductiveCasePathVisitor — dispatch correctness")
struct InductiveCasePathVisitorDispatchTests {
    /// Visitor for a leaf path: Root = Animal, Value = String.
    private struct LeafDispatchRecorder: InductiveCasePathVisitor {
        typealias Root = Animal
        typealias Value = String
        typealias Result = String

        var visitLeafCallCount = 0
        var visitBranchCallCount = 0

        mutating func visitLeaf(_: InductiveCasePath.Leaf<Animal, String>) -> String {
            visitLeafCallCount += 1
            return "leaf"
        }

        mutating func visitBranch<Next, Tail: InductiveCasePathElement>(
            _: InductiveCasePath.Branch<Animal, Next, Tail>
        ) -> String where Tail.Root == Next, Tail.Value == String {
            visitBranchCallCount += 1
            return "branch"
        }
    }

    /// Visitor for a branch path: Root = Zoo, Value = String.
    private struct BranchDispatchRecorder: InductiveCasePathVisitor {
        typealias Root = Zoo
        typealias Value = String
        typealias Result = String

        var visitLeafCallCount = 0
        var visitBranchCallCount = 0

        mutating func visitLeaf(_: InductiveCasePath.Leaf<Zoo, String>) -> String {
            visitLeafCallCount += 1
            return "leaf"
        }

        mutating func visitBranch<Next, Tail: InductiveCasePathElement>(
            _: InductiveCasePath.Branch<Zoo, Next, Tail>
        ) -> String where Tail.Root == Next, Tail.Value == String {
            visitBranchCallCount += 1
            return "branch"
        }
    }

    @Test
    func accept_onLeaf_callsVisitLeaf_notVisitBranch() {
        let leaf = InductiveCasePath.Leaf<Animal, String>(
            casePath: \Animal.Cases.cat, hopID: PathHopID(Animal.CatHop.self)
        )
        var recorder = LeafDispatchRecorder()
        let result = leaf.accept(&recorder)
        #expect(result == "leaf")
        #expect(recorder.visitLeafCallCount == 1)
        #expect(recorder.visitBranchCallCount == 0)
    }

    @Test
    func accept_onBranch_callsVisitBranch_notVisitLeaf() {
        let inner = InductiveCasePath.Leaf<Animal, String>(
            casePath: \Animal.Cases.cat, hopID: PathHopID(Animal.CatHop.self)
        )
        let branch = InductiveCasePath.Branch(
            casePath: \Zoo.Cases.exhibit, hopID: PathHopID(Zoo.ExhibitHop.self), tail: inner
        )
        var recorder = BranchDispatchRecorder()
        let result = branch.accept(&recorder)
        #expect(result == "branch")
        #expect(recorder.visitLeafCallCount == 0)
        #expect(recorder.visitBranchCallCount == 1)
    }
}

// MARK: - fold/accept equivalence

@Suite("InductiveCasePathVisitor — fold/accept equivalence")
struct InductiveCasePathFoldAcceptEquivalenceTests {
    /// A visitor that returns whether the path components are a prefix of themselves.
    private struct SelfPrefixVisitor: InductiveCasePathVisitor {
        typealias Root = Zoo
        typealias Value = String
        typealias Result = Bool

        mutating func visitLeaf(_ leaf: InductiveCasePath.Leaf<Zoo, String>) -> Bool {
            leaf.components.isPrefixOf(leaf.components)
        }

        mutating func visitBranch<Next, Tail: InductiveCasePathElement>(
            _ branch: InductiveCasePath.Branch<Zoo, Next, Tail>
        ) -> Bool where Tail.Root == Next, Tail.Value == String {
            branch.components.isPrefixOf(branch.components)
        }
    }

    @Test
    func branch_acceptAndStructuralFold_produceIdenticalResults() {
        let inner = InductiveCasePath.Leaf<Animal, String>(
            casePath: \Animal.Cases.cat, hopID: PathHopID(Animal.CatHop.self)
        )
        let branch = InductiveCasePath.Branch(
            casePath: \Zoo.Cases.exhibit, hopID: PathHopID(Zoo.ExhibitHop.self), tail: inner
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

@Suite("InductiveCasePath — fold catamorphism laws")
struct InductiveCasePathFoldCatamorphismLawTests {
    /// Law 1 — Identity: fold result is reflexively consistent.
    @Test
    func foldIdentityLaw_onLeaf() {
        let leaf = InductiveCasePath.Leaf<Animal, String>(
            casePath: \Animal.Cases.cat, hopID: PathHopID(Animal.CatHop.self)
        )
        let result = leaf.fold(
            leaf: { $0.components.isPrefixOf($0.components) },
            branch: { $0.components.isPrefixOf($0.components) }
        )
        #expect(result)
    }

    @Test
    func foldIdentityLaw_onBranch() {
        let inner = InductiveCasePath.Leaf<Animal, String>(
            casePath: \Animal.Cases.cat, hopID: PathHopID(Animal.CatHop.self)
        )
        let branch = InductiveCasePath.Branch(
            casePath: \Zoo.Cases.exhibit, hopID: PathHopID(Zoo.ExhibitHop.self), tail: inner
        )
        let result = branch.fold(
            leaf: { $0.components.isPrefixOf($0.components) },
            branch: { $0.components.isPrefixOf($0.components) }
        )
        #expect(result)
    }

    /// Law 2 — Discriminator consistency.
    @Test
    func foldDiscriminatorConsistency_leafFoldOnlyCallsLeafArm() {
        let leaf = InductiveCasePath.Leaf<Animal, String>(
            casePath: \Animal.Cases.cat, hopID: PathHopID(Animal.CatHop.self)
        )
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
        let inner = InductiveCasePath.Leaf<Animal, String>(
            casePath: \Animal.Cases.cat, hopID: PathHopID(Animal.CatHop.self)
        )
        let branch = InductiveCasePath.Branch(
            casePath: \Zoo.Cases.exhibit, hopID: PathHopID(Zoo.ExhibitHop.self), tail: inner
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
    func structuralFoldAndVisitor_agreeOnBranch() {
        let inner = InductiveCasePath.Leaf<Animal, String>(
            casePath: \Animal.Cases.cat, hopID: PathHopID(Animal.CatHop.self)
        )
        let branch = InductiveCasePath.Branch(
            casePath: \Zoo.Cases.exhibit, hopID: PathHopID(Zoo.ExhibitHop.self), tail: inner
        )
        let fromStructural = branch.fold(
            leaf: { $0.components.isPrefixOf($0.components) },
            branch: { $0.components.isPrefixOf($0.components) }
        )
        var visitor = ZooSelfPrefixVisitor()
        let fromVisitor = branch.accept(&visitor)
        #expect(fromStructural == fromVisitor)
    }

    /// Root = Zoo visitor computing self-prefix — for the generic elimination for Law 3.
    private struct ZooSelfPrefixVisitor: InductiveCasePathVisitor {
        typealias Root = Zoo
        typealias Value = String
        typealias Result = Bool

        mutating func visitLeaf(_ leaf: InductiveCasePath.Leaf<Zoo, String>) -> Bool {
            leaf.components.isPrefixOf(leaf.components)
        }

        mutating func visitBranch<Next, Tail: InductiveCasePathElement>(
            _ branch: InductiveCasePath.Branch<Zoo, Next, Tail>
        ) -> Bool where Tail.Root == Next, Tail.Value == String {
            branch.components.isPrefixOf(branch.components)
        }
    }
}
