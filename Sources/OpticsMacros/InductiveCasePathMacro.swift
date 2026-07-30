import InductiveCasePathSyntax
import InductiveKeyPathSyntax
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxMacros

// MARK: - InductiveCasePathMacro

public struct InductiveCasePathMacro: ExpressionMacro {
    // swiftlint:disable:next function_body_length
    public static func expansion(
        of node: some FreestandingMacroExpansionSyntax,
        in context: some MacroExpansionContext
    ) throws -> ExprSyntax {
        let placeholder = ExprSyntax.fatalErrorPlaceholder

        guard node.arguments.count == 1,
              let kpExpr = node.arguments.first?.expression
              .as(KeyPathExprSyntax.self) else
        {
            context.diagnose(Diagnostic(
                node: node,
                message: InductiveDiagnostic.requiresKeyPathLiteral
            ))
            return placeholder
        }
        guard let rootSyntax = kpExpr.root else {
            context.diagnose(Diagnostic(
                node: node,
                message: InductiveDiagnostic.requiresExplicitRootType,
                highlights: []
            ))
            return placeholder
        }
        let rootType = rootSyntax.trimmedDescription

        var components: [String] = []
        for comp in kpExpr.components {
            guard let prop = comp.component
                .as(KeyPathPropertyComponentSyntax.self) else
            {
                context.diagnose(Diagnostic(
                    node: Syntax(comp),
                    message: InductiveDiagnostic.unsupportedComponent(
                        comp.component.trimmedDescription
                    )
                ))
                return .fatalErrorPlaceholder
            }
            components.append(prop.declName.baseName.text)
        }
        guard !components.isEmpty else {
            context.diagnose(Diagnostic(
                node: node,
                message: InductiveDiagnostic.requiresKeyPathLiteral
            ))
            return .fatalErrorPlaceholder
        }

        return ExprSyntax(inductiveCasePath: rootType, components: components)
    }
}
