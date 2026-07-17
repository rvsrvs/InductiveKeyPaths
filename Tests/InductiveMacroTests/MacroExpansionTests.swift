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
            "InductiveKeyPath(keyPath: \\Base1.i, name: \"i\")"
        }
    }

    @Test
    func twoComponents() {
        assertMacro {
            "#inductive(\\Parent1.base1.i)"
        } expansion: {
            "InductiveKeyPath(\\Parent1.base1, name: \"base1\", \\.i, name: \"i\")"
        }
    }

    @Test
    func threeComponents() {
        assertMacro {
            "#inductive(\\GrandParent.parent1.base1.i)"
        } expansion: {
            "InductiveKeyPath(\\GrandParent.parent1, name: \"parent1\", InductiveKeyPath(\\.base1, name: \"base1\", \\.i, name: \"i\"))"
        }
    }

    @Test
    func sixComponents_triggersRecursiveTail() {
        assertMacro {
            "#inductive(\\PrimalAncestor.ancestor.greatGrandParent.grandParent.parent1.base1.i)"
        } expansion: {
            "InductiveKeyPath(\\PrimalAncestor.ancestor, name: \"ancestor\", InductiveKeyPath(\\.greatGrandParent, name: \"greatGrandParent\", InductiveKeyPath(\\.grandParent, name: \"grandParent\", InductiveKeyPath(\\.parent1, name: \"parent1\", InductiveKeyPath(\\.base1, name: \"base1\", \\.i, name: \"i\")))))"
        }
    }

    /// 7 components: six nested levels, the deepest terminating in a 2-arg leaf call.
    /// Verifies the generate() recursive case steps by 1 at every level.
    @Test
    func sevenComponents_twoComponentTail() {
        assertMacro {
            "#inductive(\\PrimalAncestor.ancestor.greatGrandParent.grandParent.parent1.base1.s.dummy)"
        } expansion: {
            "InductiveKeyPath(\\PrimalAncestor.ancestor, name: \"ancestor\", InductiveKeyPath(\\.greatGrandParent, name: \"greatGrandParent\", InductiveKeyPath(\\.grandParent, name: \"grandParent\", InductiveKeyPath(\\.parent1, name: \"parent1\", InductiveKeyPath(\\.base1, name: \"base1\", InductiveKeyPath(\\.s, name: \"s\", \\.dummy, name: \"dummy\"))))))"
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
