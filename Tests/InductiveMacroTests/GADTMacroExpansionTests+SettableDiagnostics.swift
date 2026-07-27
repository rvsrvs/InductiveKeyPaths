import MacroTesting
import MacroTestUtils
import OpticsMacros
import Testing

// MARK: - GADTMacro settable-field diagnostics (bug 82866e2)

/// Diagnostic coverage for the `@GADT(settable:)` argument: a `settable:` field that names nothing,
/// or one whose type is not identical across the cases that carry it, is a hard error rather than a
/// silently non-mutable family. Split out of `+Witness.swift` to keep each file within the 500-line
/// limit.
extension GADTMacroExpansionTests {
    /// `settable:` naming a field no case carries is a hard error, not a silently non-mutable family
    /// (bug `82866e2`): the writable role emits no mutable peers otherwise, so a mis-spelled field
    /// would produce a read-only family with no signal.
    @Test
    func gadt_borrowedWitness_settableFieldNotFound_emitsError() {
        assertMacro {
            """
            @GADT(namespace: WChain.self, operations: WChainAccessing.self, witness: .borrowed, settable: "notaField")
            enum Signature<Root, Next, Value> {
                case leaf(root: Root, value: Int)
                case branch(head: Root, value: Int, tail: Inductive<Next, Value>)
            }
            """
        } diagnostics: {
            """
            @GADT(namespace: WChain.self, operations: WChainAccessing.self, witness: .borrowed, settable: "notaField")
            ┬─────────────────────────────────────────────────────────────────────────────────────────────────────────
            ╰─ 🛑 @GADT(settable: "notaField") names a field that no case carries as a direct stored value — check the spelling. The writable role emits no mutable peers otherwise.
            enum Signature<Root, Next, Value> {
                case leaf(root: Root, value: Int)
                case branch(head: Root, value: Int, tail: Inductive<Next, Value>)
            }
            """
        }
    }

    /// `settable:` naming a field whose type is not identical across the cases that carry it is a
    /// hard error (bug `82866e2`) — a settable requirement must be one type across the family, so the
    /// generator must not silently pick an arbitrary first-match type.
    @Test
    func gadt_borrowedWitness_settableFieldTypeConflict_emitsError() {
        assertMacro {
            """
            @GADT(namespace: WChain.self, operations: WChainAccessing.self, witness: .borrowed, settable: "value")
            enum Signature<Root, Next, Value> {
                case leaf(root: Root, value: Int)
                case branch(head: Root, value: String, tail: Inductive<Next, Value>)
            }
            """
        } diagnostics: {
            """
            @GADT(namespace: WChain.self, operations: WChainAccessing.self, witness: .borrowed, settable: "value")
            ┬─────────────────────────────────────────────────────────────────────────────────────────────────────
            ╰─ 🛑 @GADT(settable: "value") must have one type across all cases, but the cases carry it as Int, String.
            enum Signature<Root, Next, Value> {
                case leaf(root: Root, value: Int)
                case branch(head: Root, value: String, tail: Inductive<Next, Value>)
            }
            """
        }
    }
}
