import InductiveKeyPathSyntax
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxMacros

// MARK: - InductiveDiagnostic

enum InductiveDiagnostic: DiagnosticMessage {
    case requiresKeyPathLiteral
    case requiresExplicitRootType
    case unsupportedComponent(String)

    var message: String {
        switch self {
            case .requiresKeyPathLiteral:
                #"#inductive requires a key path literal, e.g. \GrandParent.parent1.base1.i"#
            case .requiresExplicitRootType:
                #"#inductive requires an explicit root type, e.g. \GrandParent.parent1 not \.parent1"#
            case let .unsupportedComponent(raw):
                "#inductive does not support '\(raw)' — only stored-property access is supported in v1"
        }
    }

    var diagnosticID: MessageID {
        switch self {
            case .requiresKeyPathLiteral:
                MessageID(domain: "InductiveMacro", id: "requiresKeyPathLiteral")
            case .requiresExplicitRootType:
                MessageID(domain: "InductiveMacro", id: "requiresExplicitRootType")
            case .unsupportedComponent:
                MessageID(domain: "InductiveMacro", id: "unsupportedComponent")
        }
    }

    var severity: DiagnosticSeverity {
        .error
    }
}

// MARK: - InductiveMacro

public struct InductiveMacro: ExpressionMacro {
    public static func expansion(
        of node: some FreestandingMacroExpansionSyntax,
        in context: some MacroExpansionContext
    ) throws -> ExprSyntax {
        // fatalError() returns Never, satisfying any type requirement without causing
        // recursive macro expansion (which returning the original macro call would).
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

        return ExprSyntax(inductiveKeyPath: rootType, components: components)
    }
}

// MARK: - AnyInductiveKeyPathMacro

/// Expands `#inductive(\Root.a.b)` to `AnyInductiveKeyPath(InductiveKeyPath.Branch(step: \Root.a, name: "a", tail:
/// InductiveKeyPath.Leaf(step: \.b, name: "b")))`,
/// erasing the intermediate type so the caller doesn't need to annotate it.
public struct AnyInductiveKeyPathMacro: ExpressionMacro {
    public static func expansion(
        of node: some FreestandingMacroExpansionSyntax,
        in context: some MacroExpansionContext
    ) throws -> ExprSyntax {
        let inner = try InductiveMacro.expansion(of: node, in: context)
        // If InductiveMacro already diagnosed an error it returns fatalError().
        // Pass that through unchanged — fatalError() satisfies any return type.
        if let call = inner.as(FunctionCallExprSyntax.self),
           let callee = call.calledExpression.as(DeclReferenceExprSyntax.self),
           callee.baseName.text == "fatalError"
        {
            return inner
        }
        return ExprSyntax(FunctionCallExprSyntax(
            calledExpression: ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier("AnyInductiveKeyPath"))),
            leftParen: .leftParenToken(),
            arguments: LabeledExprListSyntax([
                LabeledExprSyntax(expression: inner),
            ]),
            rightParen: .rightParenToken()
        ))
    }
}
