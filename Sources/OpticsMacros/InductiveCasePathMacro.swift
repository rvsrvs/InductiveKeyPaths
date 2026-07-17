import InductiveCasePathSyntax
import InductiveKeyPathSyntax
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxMacros

// MARK: - InductiveCasePathMacro

public struct InductiveCasePathMacro: ExpressionMacro {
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

// MARK: - AnyInductiveCasePathMacro

/// Expands `#inductive(\Root.Cases.x)` to `AnyInductiveCasePath(InductiveCasePath(...))`,
/// erasing `Next` so the caller does not need to annotate it.
public struct AnyInductiveCasePathMacro: ExpressionMacro {
    public static func expansion(
        of node: some FreestandingMacroExpansionSyntax,
        in context: some MacroExpansionContext
    ) throws -> ExprSyntax {
        let inner = try InductiveCasePathMacro.expansion(of: node, in: context)
        if let call = inner.as(FunctionCallExprSyntax.self),
           let callee = call.calledExpression.as(DeclReferenceExprSyntax.self),
           callee.baseName.text == "fatalError"
        {
            return inner
        }
        return ExprSyntax(FunctionCallExprSyntax(
            calledExpression: ExprSyntax(DeclReferenceExprSyntax(
                baseName: .identifier("AnyInductiveCasePath")
            )),
            leftParen: .leftParenToken(),
            arguments: LabeledExprListSyntax([
                LabeledExprSyntax(expression: inner),
            ]),
            rightParen: .rightParenToken()
        ))
    }
}
