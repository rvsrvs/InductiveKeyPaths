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
            "InductiveKeyPath.Leaf(step: \\Base1.i, name: \"i\")"
        }
    }

    @Test
    func twoComponents() {
        assertMacro {
            "#inductive(\\Parent1.base1.i)"
        } expansion: {
            "InductiveKeyPath.Branch(step: \\Parent1.base1, name: \"base1\", tail: InductiveKeyPath.Leaf(step: \\.i, name: \"i\"))"
        }
    }

    @Test
    func threeComponents() {
        assertMacro {
            "#inductive(\\GrandParent.parent1.base1.i)"
        } expansion: {
            "InductiveKeyPath.Branch(step: \\GrandParent.parent1, name: \"parent1\", tail: InductiveKeyPath.Branch(step: \\.base1, name: \"base1\", tail: InductiveKeyPath.Leaf(step: \\.i, name: \"i\")))"
        }
    }

    @Test
    func sixComponents_triggersRecursiveTail() {
        assertMacro {
            "#inductive(\\PrimalAncestor.ancestor.greatGrandParent.grandParent.parent1.base1.i)"
        } expansion: {
            "InductiveKeyPath.Branch(step: \\PrimalAncestor.ancestor, name: \"ancestor\", tail: InductiveKeyPath.Branch(step: \\.greatGrandParent, name: \"greatGrandParent\", tail: InductiveKeyPath.Branch(step: \\.grandParent, name: \"grandParent\", tail: InductiveKeyPath.Branch(step: \\.parent1, name: \"parent1\", tail: InductiveKeyPath.Branch(step: \\.base1, name: \"base1\", tail: InductiveKeyPath.Leaf(step: \\.i, name: \"i\"))))))"
        }
    }

    /// 7 components: six nested levels, the deepest terminating in a leaf.
    /// Verifies the generate() recursive case steps by 1 at every level.
    @Test
    func sevenComponents_deepLeaf() {
        assertMacro {
            "#inductive(\\PrimalAncestor.ancestor.greatGrandParent.grandParent.parent1.base1.s.dummy)"
        } expansion: {
            "InductiveKeyPath.Branch(step: \\PrimalAncestor.ancestor, name: \"ancestor\", tail: InductiveKeyPath.Branch(step: \\.greatGrandParent, name: \"greatGrandParent\", tail: InductiveKeyPath.Branch(step: \\.grandParent, name: \"grandParent\", tail: InductiveKeyPath.Branch(step: \\.parent1, name: \"parent1\", tail: InductiveKeyPath.Branch(step: \\.base1, name: \"base1\", tail: InductiveKeyPath.Branch(step: \\.s, name: \"s\", tail: InductiveKeyPath.Leaf(step: \\.dummy, name: \"dummy\")))))))"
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

// MARK: - #inductiveWritable expansion (the writable lens term-former)

@Suite(
    "InductiveWritableMacro expansion",
    .macros(["inductiveWritable": InductiveWritableMacro.self], record: RecordingUtilities.recordMode)
)
struct InductiveWritableMacroExpansionTests {
    @Test
    func leaf() {
        assertMacro {
            "#inductiveWritable(\\Base1.i)"
        } expansion: {
            "InductiveWritableKeyPath.Leaf(step: \\Base1.i, name: \"i\")"
        }
    }

    @Test
    func twoComponents() {
        assertMacro {
            "#inductiveWritable(\\Parent1.base1.i)"
        } expansion: {
            "InductiveWritableKeyPath.Branch(step: \\Parent1.base1, name: \"base1\", tail: InductiveWritableKeyPath.Leaf(step: \\.i, name: \"i\"))"
        }
    }

    @Test
    func threeComponents() {
        assertMacro {
            "#inductiveWritable(\\GrandParent.parent1.base1.i)"
        } expansion: {
            "InductiveWritableKeyPath.Branch(step: \\GrandParent.parent1, name: \"parent1\", tail: InductiveWritableKeyPath.Branch(step: \\.base1, name: \"base1\", tail: InductiveWritableKeyPath.Leaf(step: \\.i, name: \"i\")))"
        }
    }

    @Test
    func missingRootType_emitsDiagnostic() {
        assertMacro {
            "#inductiveWritable(\\.parent1.base1.i)"
        } diagnostics: {
            """
            #inductiveWritable(\\.parent1.base1.i)
            ╰─ 🛑 #inductive requires an explicit root type, e.g. \\GrandParent.parent1 not \\.parent1
            """
        }
    }
}
