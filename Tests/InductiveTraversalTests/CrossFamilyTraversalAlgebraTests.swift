import InductiveTraversal
import Testing

// MARK: - Cross-family traversal isSuperpath test (Phase 5)

// Phase 5: verify that an `InductiveTraversal.Leaf` path participates correctly in the
// `HopSequence` prefix-comparison algebra alongside `InductiveWritableKeyPath.Leaf`.
//
// Until real `PathHopID` tokens are emitted by `@Traversal` (bug 09e723df), traversal paths
// carry `StructuralNil` for their `components`. `StructuralNil.isPrefixOf` always returns `true`,
// so a traversal leaf is vacuously a superpath of every other path — which is the semantically
// correct placeholder behaviour (a traversal touches *all* focuses).
//
// The test below closes bug 6794a2c by demonstrating that the `HopSequence` infrastructure
// correctly handles the cross-family case between the traversal family and the writable-key-path
// family without any shared protocol base.

private enum MembersHop {} // placeholder token for a writable-key-path leaf step

@Suite("Cross-family traversal isSuperpath (Phase 5)")
struct CrossFamilyTraversalAlgebraTests {
    /// A traversal leaf focusing on `Department.members`.
    private var membersTraversal: InductiveTraversal.Leaf<Department, Member> {
        InductiveTraversal.Leaf(step: \.members)
    }

    /// A writable-key-path leaf focusing on `Department.members` using a real `PathHopID` token.
    private var membersWritable: InductiveWritableKeyPath.Leaf<Department, [Member]> {
        InductiveWritableKeyPath.Leaf(step: \.members, hopID: PathHopID(MembersHop.self))
    }

    /// The traversal leaf's `StructuralNil` components are vacuously a prefix of any path.
    ///
    /// `StructuralNil.isPrefixOf` always returns `true` — the empty sequence is a prefix of
    /// every sequence. This means a traversal leaf (placeholder components) is reported as a
    /// superpath of any other path, which is consistent with a traversal covering all focuses.
    @Test
    func crossFamily_traversalComponents_isPrefixOf_writableComponents() {
        // StructuralNil.isPrefixOf(_:) always returns true (empty sequence is a prefix of all)
        let isPrefix = membersTraversal.components.isPrefixOf(membersWritable.components)
        #expect(isPrefix)
    }

    /// The writable-key-path leaf's real components are NOT a prefix of the traversal's
    /// `StructuralNil` components.
    ///
    /// `StructuralProduct(hopID, StructuralNil()).isPrefixOf(StructuralNil())` calls
    /// `StructuralNil().checkHead(matching: hopID, then:)` which always returns `false`
    /// (no head to match). The writable leaf is not a superpath of the traversal.
    @Test
    func crossFamily_writableComponents_isNotPrefixOf_traversalComponents() {
        let isPrefix = membersWritable.components.isPrefixOf(membersTraversal.components)
        #expect(!isPrefix)
    }

    /// Reflexivity: traversal's `StructuralNil` components are a prefix of themselves.
    @Test
    func traversalComponents_isPrefixOf_itself() {
        let isPrefix = membersTraversal.components.isPrefixOf(membersTraversal.components)
        #expect(isPrefix)
    }
}

// MARK: - Fixture types (local to this file)

private struct Member: Sendable, Equatable {
    var score: Int
}

private struct Department: Sendable, Equatable {
    var members: [Member]
}
