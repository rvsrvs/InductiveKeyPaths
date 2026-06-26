import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxMacros

// MARK: - Diagnostic messages

enum InductiveDiagnostic: DiagnosticMessage {
    case requiresKeyPathLiteral
    case requiresExplicitRootType
    case unsupportedComponent(String)

    var message: String {
        switch self {
        case .requiresKeyPathLiteral:
            return #"#inductive requires a key path literal, e.g. \GrandParent.parent1.base1.i"#
        case .requiresExplicitRootType:
            return #"#inductive requires an explicit root type, e.g. \GrandParent.parent1 not \.parent1"#
        case .unsupportedComponent(let raw):
            return "#inductive does not support '\(raw)' — only stored-property access is supported in v1"
        }
    }

    var diagnosticID: MessageID {
        switch self {
        case .requiresKeyPathLiteral:
            return MessageID(domain: "InductiveMacro", id: "requiresKeyPathLiteral")
        case .requiresExplicitRootType:
            return MessageID(domain: "InductiveMacro", id: "requiresExplicitRootType")
        case .unsupportedComponent:
            return MessageID(domain: "InductiveMacro", id: "unsupportedComponent")
        }
    }

    var severity: DiagnosticSeverity { .error }
}

// MARK: - Macro implementation

public struct InductiveMacro: ExpressionMacro {
    public static func expansion(
        of node: some FreestandingMacroExpansionSyntax,
        in context: some MacroExpansionContext
    ) throws -> ExprSyntax {
        // fatalError() returns Never, satisfying any type requirement without causing
        // recursive macro expansion (which returning the original macro call would).
        let placeholder = ExprSyntax(stringLiteral: "fatalError()")

        guard node.arguments.count == 1,
              let kpExpr = node.arguments.first?.expression.as(KeyPathExprSyntax.self)
        else {
            context.diagnose(Diagnostic(node: node, message: InductiveDiagnostic.requiresKeyPathLiteral))
            return placeholder
        }

        guard let rootSyntax = kpExpr.root else {
            context.diagnose(Diagnostic(node: node, message: InductiveDiagnostic.requiresExplicitRootType, highlights: []))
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
                return ExprSyntax(stringLiteral: "fatalError()")
            }
            components.append(prop.declName.baseName.text)
        }
        guard !components.isEmpty else {
            context.diagnose(Diagnostic(node: node, message: InductiveDiagnostic.requiresKeyPathLiteral))
            return ExprSyntax(stringLiteral: "fatalError()")
        }

        return ExprSyntax(stringLiteral: generate(root: rootType, components: components))
    }
}

// MARK: - Code generation

private extension InductiveMacro {
    /// Produces the `InductiveKeyPath(...)` expression string.
    ///
    /// - Parameters:
    ///   - root:       Explicit root type name for the outermost call. Pass `nil`
    ///                 for nested tail calls — root is inferred from the outer constraint.
    ///   - components: Remaining property-name segments to consume.
    static func generate(root: String?, components: [String]) -> String {
        precondition(!components.isEmpty)

        func kp(_ i: Int) -> String {
            if i == 0, let r = root { return "\\\(r).\(components[0])" }
            return "\\.\(components[i])"
        }

        switch components.count {
        case 1:
            return "InductiveKeyPath(keyPath: \(kp(0)))"
        case 2...5:
            let args = components.indices.map { kp($0) }.joined(separator: ", ")
            return "InductiveKeyPath(\(args))"
        default:
            let head = (0..<5).map { kp($0) }.joined(separator: ", ")
            let tail = generate(root: nil, components: Array(components.dropFirst(5)))
            return "InductiveKeyPath(\(head), \(tail))"
        }
    }
}
