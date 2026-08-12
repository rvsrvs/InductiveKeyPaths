import GADTMacroPasses
import InductiveKeyPathSyntax
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxMacros

// MARK: - InductiveWritableMacro

/// Backs the `#inductiveWritable` term-former — the read-write **lens** parallel to
/// ``InductiveMacro``. It emits `InductiveWritableKeyPath.Leaf`/`Branch` constructors from a
/// composed `WritableKeyPath` literal (D2). The term-former is a distinctly named macro rather
/// than a `writable:` overload of `#inductive`: overloading a freestanding expression macro
/// defeats Swift's type-directed re-expansion of the bare `#inductive(_:)` into
/// `some InductiveKeyPathElement` contexts, so a separate name keeps the read-only form
/// byte-for-byte unchanged.
public struct InductiveWritableMacro: ExpressionMacro {
    public static func expansion(
        of node: some FreestandingMacroExpansionSyntax,
        in context: some MacroExpansionContext
    ) throws -> ExprSyntax {
        guard let parsed = InductiveMacro.parse(node: node, context: context) else {
            return ExprSyntax.fatalErrorPlaceholder
        }
        return InductiveMacro.spine(parsed: parsed, namespace: "InductiveWritableKeyPath")
    }
}
