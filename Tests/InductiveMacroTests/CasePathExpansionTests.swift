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
            "InductiveCasePath.Leaf(casePath: \\Root1.Cases.direct, hopID: PathHopID(Root1.DirectHop.self), prismWitness: AnyPrismWitness(Root1._DirectPrism.self))"
        }
    }

    @Test
    func oneHop_voidCase() {
        assertMacro {
            "#inductive(\\Root1.Cases.unit)"
        } expansion: {
            "InductiveCasePath.Leaf(casePath: \\Root1.Cases.unit, hopID: PathHopID(Root1.UnitHop.self), prismWitness: AnyPrismWitness(Root1._UnitPrism.self))"
        }
    }

    @Test
    func twoHop_branchAndLeaf() {
        assertMacro {
            "#inductive(\\Root1.Cases.branch.left)"
        } expansion: {
            "InductiveCasePath.Branch(casePath: \\Root1.Cases.branch, hopID: PathHopID(Root1.BranchHop.self), prismWitness: AnyPrismWitness(Root1._BranchPrism.self), tail: InductiveCasePath.Leaf(casePath: \\.left, hopID: PathHopID(LeftHop.self)))"
        }
    }

    @Test
    func threeHop_branchAndNestedPair() {
        assertMacro {
            "#inductive(\\Root1.Cases.branch.left.x)"
        } expansion: {
            "InductiveCasePath.Branch(casePath: \\Root1.Cases.branch, hopID: PathHopID(Root1.BranchHop.self), prismWitness: AnyPrismWitness(Root1._BranchPrism.self), tail: InductiveCasePath.Branch(casePath: \\.left, hopID: PathHopID(LeftHop.self), tail: InductiveCasePath.Leaf(casePath: \\.x, hopID: PathHopID(XHop.self))))"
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
