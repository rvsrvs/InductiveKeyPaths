import MacroTesting
import MacroTestUtils
import OpticsMacros
import Testing

@Suite(
    "InductiveCasePathMacro expansion",
    .macros(["inductive": InductiveCasePathMacro.self], record: RecordingUtilities.recordMode)
)
struct CasePathExpansionTests {
    @Test
    func oneHop_singleValueCase() {
        assertMacro {
            "#inductive(\\Root1.Cases.direct)"
        } expansion: {
            "InductiveCasePathLeaf(casePath: \\Root1.Cases.direct, name: \"direct\")"
        }
    }

    @Test
    func oneHop_voidCase() {
        assertMacro {
            "#inductive(\\Root1.Cases.unit)"
        } expansion: {
            "InductiveCasePathLeaf(casePath: \\Root1.Cases.unit, name: \"unit\")"
        }
    }

    @Test
    func twoHop_branchAndLeaf() {
        assertMacro {
            "#inductive(\\Root1.Cases.branch.left)"
        } expansion: {
            "InductiveCasePathBranch(casePath: \\Root1.Cases.branch, name: \"branch\", tail: InductiveCasePathLeaf(casePath: \\.left, name: \"left\"))"
        }
    }

    @Test
    func threeHop_branchAndNestedPair() {
        assertMacro {
            "#inductive(\\Root1.Cases.branch.left.x)"
        } expansion: {
            "InductiveCasePathBranch(casePath: \\Root1.Cases.branch, name: \"branch\", tail: InductiveCasePathBranch(casePath: \\.left, name: \"left\", tail: InductiveCasePathLeaf(casePath: \\.x, name: \"x\")))"
        }
    }

    @Test
    func missingRootType_emitsDiagnostic() {
        assertMacro {
            "#inductive(\\.branch.left)"
        } diagnostics: {
            """
            #inductive(\\.branch.left)
            ╰─ 🛑 #inductive requires an explicit root type, e.g. \\GrandParent.parent1 not \\.parent1
            """
        }
    }

    @Test
    func missingKeyPathLiteral_emitsDiagnostic() {
        assertMacro {
            "#inductive(42)"
        } diagnostics: {
            """
            #inductive(42)
            ┬─────────────
            ╰─ 🛑 #inductive requires a key path literal, e.g. \\GrandParent.parent1.base1.i
            """
        }
    }
}

@Suite(
    "AnyInductiveCasePathMacro expansion",
    .macros(["inductive": AnyInductiveCasePathMacro.self], record: RecordingUtilities.recordMode)
)
struct AnyInductiveCasePathExpansionTests {
    @Test
    func oneHop_wrapsInAnyInductiveCasePath() {
        assertMacro {
            "#inductive(\\Root1.Cases.branch)"
        } expansion: {
            "AnyInductiveCasePath(InductiveCasePathLeaf(casePath: \\Root1.Cases.branch, name: \"branch\"))"
        }
    }
}
