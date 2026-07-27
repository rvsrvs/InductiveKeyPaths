import InductiveKeyPathSyntax
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxMacros

// MARK: - InductiveWritableMacro

/// Backs the `#inductiveWritable` term-former — the read-write **lens** parallel to
/// ``InductiveMacro``. It emits `InductiveWritableKeyPath.Leaf`/`Branch` constructors from a composed
/// `WritableKeyPath` literal (D2). The term-former is a distinctly named macro rather than a
/// `writable:` overload of `#inductive`: overloading a freestanding expression macro defeats Swift's
/// type-directed re-expansion of the bare `#inductive(_:)` into `some InductiveKeyPathElement`
/// contexts, so a separate name keeps the read-only form byte-for-byte unchanged.
public struct InductiveWritableMacro: ExpressionMacro {
    public static func expansion(
        of node: some FreestandingMacroExpansionSyntax,
        in context: some MacroExpansionContext
    ) throws -> ExprSyntax {
        let placeholder = ExprSyntax.fatalErrorPlaceholder

        guard node.arguments.count == 1,
              let kpExpr = node.arguments.first?.expression.as(KeyPathExprSyntax.self) else
        {
            context.diagnose(Diagnostic(node: node, message: InductiveDiagnostic.requiresKeyPathLiteral))
            return placeholder
        }

        guard let rootSyntax = kpExpr.root else {
            context.diagnose(
                Diagnostic(node: node, message: InductiveDiagnostic.requiresExplicitRootType, highlights: [])
            )
            return placeholder
        }
        let rootType = rootSyntax.trimmedDescription

        var components: [String] = []
        for comp in kpExpr.components {
            guard let prop = comp.component.as(KeyPathPropertyComponentSyntax.self) else {
                context.diagnose(Diagnostic(
                    node: Syntax(comp),
                    message: InductiveDiagnostic.unsupportedComponent(comp.component.trimmedDescription)
                ))
                return .fatalErrorPlaceholder
            }
            components.append(prop.declName.baseName.text)
        }
        guard !components.isEmpty else {
            context.diagnose(Diagnostic(node: node, message: InductiveDiagnostic.requiresKeyPathLiteral))
            return .fatalErrorPlaceholder
        }

        return ExprSyntax(inductiveKeyPath: rootType, components: components, namespace: "InductiveWritableKeyPath")
    }
}
