import MacroTesting
import MacroTestUtils
import OpticsMacros
import Testing

// MARK: - Phase 4 Judge tests

// Judge 1: `@Traversal var members: [Member]` on `Organization` expands to
//          a `MembersHop` token and `MembersPath: DependentTypes` struct.
// Judge 2: `#inductiveTraversal(\Organization.members)` produces an
//          `InductiveTraversal.Leaf<Organization, Member>` — confirmed by type-check.

@Suite(
    "TraversalMacro expansion — @Traversal property annotation",
    .macros(["Traversal": TraversalMacro.self], record: RecordingUtilities.recordMode)
)
struct TraversalMacroExpansionTests {
    /// Phase 4 Judge 1: `@Traversal var members: [Member]` on `Organization` expands to
    /// the zero-byte `MembersHop` hop token and the `MembersPath: DependentTypes` struct
    /// whose `value` is `InductiveTraversal.Leaf(step: \Organization.members)`.
    @Test
    func arrayProperty_generatesHopAndPath() {
        assertMacro {
            """
            struct Organization {
                @Traversal var members: [Member]
            }
            """
        } expansion: {
            """
            struct Organization {
                var members: [Member]

                public enum MembersHop {
                }

                public struct MembersPath: DependentTypes {
                    public static let value = InductiveTraversal.Leaf(step: \\Organization.members)
                }
            }
            """
        }
    }
}

@Suite(
    "InductiveTraversalMacro expansion — #inductiveTraversal term-former",
    .macros(["inductiveTraversal": InductiveTraversalMacro.self], record: RecordingUtilities.recordMode)
)
struct InductiveTraversalMacroExpansionTests {
    /// Phase 4 Judge 2: `#inductiveTraversal(\Organization.members)` expands to
    /// `InductiveTraversal.Leaf(step: \Organization.members)` — a concrete leaf value
    /// whose type is `InductiveTraversal.Leaf<Organization, Member>`.
    @Test
    func singleHop_leaf() {
        assertMacro {
            "#inductiveTraversal(\\Organization.members)"
        } expansion: {
            "InductiveTraversal.Leaf(step: \\Organization.members)"
        }
    }
}
