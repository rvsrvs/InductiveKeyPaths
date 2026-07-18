import MacroTesting
import MacroTestUtils
import OpticsMacros
import Testing

@Suite(
    "InductiveMacro expansion",
    .macros([InductiveMacro.self], record: RecordingUtilities.recordMode)
)
struct InductiveMacroExpansionTests {
    @Test
    func leaf() {
        assertMacro {
            "#inductive(\\Base1.i)"
        } expansion: {
            "InductiveKeyPathLeaf(step: \\Base1.i, name: \"i\")"
        }
    }

    @Test
    func twoComponents() {
        assertMacro {
            "#inductive(\\Parent1.base1.i)"
        } expansion: {
            "InductiveKeyPathBranch(step: \\Parent1.base1, name: \"base1\", tail: InductiveKeyPathLeaf(step: \\.i, name: \"i\"))"
        }
    }

    @Test
    func threeComponents() {
        assertMacro {
            "#inductive(\\GrandParent.parent1.base1.i)"
        } expansion: {
            "InductiveKeyPathBranch(step: \\GrandParent.parent1, name: \"parent1\", tail: InductiveKeyPathBranch(step: \\.base1, name: \"base1\", tail: InductiveKeyPathLeaf(step: \\.i, name: \"i\")))"
        }
    }

    @Test
    func sixComponents_triggersRecursiveTail() {
        assertMacro {
            "#inductive(\\PrimalAncestor.ancestor.greatGrandParent.grandParent.parent1.base1.i)"
        } expansion: {
            "InductiveKeyPathBranch(step: \\PrimalAncestor.ancestor, name: \"ancestor\", tail: InductiveKeyPathBranch(step: \\.greatGrandParent, name: \"greatGrandParent\", tail: InductiveKeyPathBranch(step: \\.grandParent, name: \"grandParent\", tail: InductiveKeyPathBranch(step: \\.parent1, name: \"parent1\", tail: InductiveKeyPathBranch(step: \\.base1, name: \"base1\", tail: InductiveKeyPathLeaf(step: \\.i, name: \"i\"))))))"
        }
    }

    /// 7 components: six nested levels, the deepest terminating in a leaf.
    /// Verifies the generate() recursive case steps by 1 at every level.
    @Test
    func sevenComponents_deepLeaf() {
        assertMacro {
            "#inductive(\\PrimalAncestor.ancestor.greatGrandParent.grandParent.parent1.base1.s.dummy)"
        } expansion: {
            "InductiveKeyPathBranch(step: \\PrimalAncestor.ancestor, name: \"ancestor\", tail: InductiveKeyPathBranch(step: \\.greatGrandParent, name: \"greatGrandParent\", tail: InductiveKeyPathBranch(step: \\.grandParent, name: \"grandParent\", tail: InductiveKeyPathBranch(step: \\.parent1, name: \"parent1\", tail: InductiveKeyPathBranch(step: \\.base1, name: \"base1\", tail: InductiveKeyPathBranch(step: \\.s, name: \"s\", tail: InductiveKeyPathLeaf(step: \\.dummy, name: \"dummy\")))))))"
        }
    }

    /// Run once with MACRO_TESTING_RECORD=missing to capture the exact visual
    /// diagnostic string (source line + arrow markers + 🛑 message).
    @Test
    func missingRootType_emitsDiagnostic() {
        assertMacro {
            "#inductive(\\.parent1.base1.i)"
        } diagnostics: {
            """
            #inductive(\\.parent1.base1.i)
            ╰─ 🛑 #inductive requires an explicit root type, e.g. \\GrandParent.parent1 not \\.parent1
            """
        }
    }
}
