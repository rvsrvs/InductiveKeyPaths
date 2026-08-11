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
        let placeholder = ExprSyntax.fatalErrorPlaceholder

        // I1 — key-path literal parsing (shared with #inductive)
        let parsePass = KeyPathLiteralParsingPass()
        let parseInput = KeyPathLiteralParsingInput(node: node)
        let parseOutput: KeyPathLiteralParsingOutput
        do {
            parseOutput = try parsePass.run(parseInput)
        } catch {
            // `parsePass` uses throws(GADTPassError); `error` is statically GADTPassError here.
            switch error {
                case .missingArgument:
                    context.diagnose(Diagnostic(node: node, message: InductiveDiagnostic.requiresKeyPathLiteral))
                case let .unexpectedShape(_, detail) where detail.contains("explicit root type"):
                    context.diagnose(
                        Diagnostic(node: node, message: InductiveDiagnostic.requiresExplicitRootType, highlights: [])
                    )
                case let .unexpectedShape(_, detail):
                    let raw = detail.hasPrefix("unsupported component '")
                        ? String(detail.dropFirst("unsupported component '".count).dropLast())
                        : detail
                    context.diagnose(Diagnostic(node: node, message: InductiveDiagnostic.unsupportedComponent(raw)))
                case .wrongAttachmentKind:
                    // KeyPathLiteralParsingPass never throws wrongAttachmentKind;
                    // present for exhaustiveness only.
                    context.diagnose(Diagnostic(node: node, message: InductiveDiagnostic.requiresKeyPathLiteral))
            }
            return placeholder
        }

        // I2 — GADT spine expression build (IIFE form for freestanding writable macro)
        // `#inductiveWritable` is the read-write analogue of `#inductive`; it emits the same
        // IIFE closure pattern using `DependentWritableHop` and `WritableKeyPath<Root, _>` so
        // the Swift type-checker threads intermediate types through associated types without
        // the macro knowing them at expansion time. Cross-family hop ID equality is preserved:
        // both families emit `PathHopID({Root}.{Cap}Hop.self)` for the same property path.
        // The parse pass guarantees `rootType` is present (throws requiresExplicitRootType otherwise).
        return ExprSyntax(
            inductiveWritableKeyPathIIFE: parseOutput.rootType,
            components: parseOutput.components,
            namespace: "InductiveWritableKeyPath"
        )
    }
}
