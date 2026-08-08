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
            "InductiveKeyPath.Leaf(step: \\Base1.i, hopID: PathHopID(IHop.self))"
        }
    }

    @Test
    func twoComponents() {
        assertMacro {
            "#inductive(\\Parent1.base1.i)"
        } expansion: {
            "InductiveKeyPath.Branch(step: \\Parent1.base1, hopID: PathHopID(Base1Hop.self), tail: InductiveKeyPath.Leaf(step: \\.i, hopID: PathHopID(IHop.self)))"
        }
    }

    @Test
    func threeComponents() {
        assertMacro {
            "#inductive(\\GrandParent.parent1.base1.i)"
        } expansion: {
            "InductiveKeyPath.Branch(step: \\GrandParent.parent1, hopID: PathHopID(Parent1Hop.self), tail: InductiveKeyPath.Branch(step: \\.base1, hopID: PathHopID(Base1Hop.self), tail: InductiveKeyPath.Leaf(step: \\.i, hopID: PathHopID(IHop.self))))"
        }
    }

    @Test
    func sixComponents_triggersRecursiveTail() {
        assertMacro {
            "#inductive(\\PrimalAncestor.ancestor.greatGrandParent.grandParent.parent1.base1.i)"
        } expansion: {
            "InductiveKeyPath.Branch(step: \\PrimalAncestor.ancestor, hopID: PathHopID(AncestorHop.self), tail: InductiveKeyPath.Branch(step: \\.greatGrandParent, hopID: PathHopID(GreatGrandParentHop.self), tail: InductiveKeyPath.Branch(step: \\.grandParent, hopID: PathHopID(GrandParentHop.self), tail: InductiveKeyPath.Branch(step: \\.parent1, hopID: PathHopID(Parent1Hop.self), tail: InductiveKeyPath.Branch(step: \\.base1, hopID: PathHopID(Base1Hop.self), tail: InductiveKeyPath.Leaf(step: \\.i, hopID: PathHopID(IHop.self)))))))"
        }
    }

    /// 7 components: six nested levels, the deepest terminating in a leaf.
    /// Verifies the generate() recursive case steps by 1 at every level.
    @Test
    func sevenComponents_deepLeaf() {
        assertMacro {
            "#inductive(\\PrimalAncestor.ancestor.greatGrandParent.grandParent.parent1.base1.s.dummy)"
        } expansion: {
            "InductiveKeyPath.Branch(step: \\PrimalAncestor.ancestor, hopID: PathHopID(AncestorHop.self), tail: InductiveKeyPath.Branch(step: \\.greatGrandParent, hopID: PathHopID(GreatGrandParentHop.self), tail: InductiveKeyPath.Branch(step: \\.grandParent, hopID: PathHopID(GrandParentHop.self), tail: InductiveKeyPath.Branch(step: \\.parent1, hopID: PathHopID(Parent1Hop.self), tail: InductiveKeyPath.Branch(step: \\.base1, hopID: PathHopID(Base1Hop.self), tail: InductiveKeyPath.Branch(step: \\.s, hopID: PathHopID(SHop.self), tail: InductiveKeyPath.Leaf(step: \\.dummy, hopID: PathHopID(DummyHop.self))))))))"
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
            "InductiveWritableKeyPath.Leaf(step: \\Base1.i, hopID: PathHopID(IHop.self))"
        }
    }

    @Test
    func twoComponents() {
        assertMacro {
            "#inductiveWritable(\\Parent1.base1.i)"
        } expansion: {
            "InductiveWritableKeyPath.Branch(step: \\Parent1.base1, hopID: PathHopID(Base1Hop.self), tail: InductiveWritableKeyPath.Leaf(step: \\.i, hopID: PathHopID(IHop.self)))"
        }
    }

    @Test
    func threeComponents() {
        assertMacro {
            "#inductiveWritable(\\GrandParent.parent1.base1.i)"
        } expansion: {
            "InductiveWritableKeyPath.Branch(step: \\GrandParent.parent1, hopID: PathHopID(Parent1Hop.self), tail: InductiveWritableKeyPath.Branch(step: \\.base1, hopID: PathHopID(Base1Hop.self), tail: InductiveWritableKeyPath.Leaf(step: \\.i, hopID: PathHopID(IHop.self))))"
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
