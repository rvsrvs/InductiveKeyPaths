import GADTMacroPasses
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
        guard let parsed = parse(node: node, context: context) else {
            return ExprSyntax.fatalErrorPlaceholder
        }
        return Self.spine(parsed: parsed, namespace: "InductiveKeyPath")
    }

    static func parse(
        node: some FreestandingMacroExpansionSyntax,
        context: some MacroExpansionContext
    ) -> KeyPathLiteralParsingOutput? {
        do {
            return try KeyPathLiteralParsingPass().run(KeyPathLiteralParsingInput(node: node))
        } catch {
            context.diagnose(Diagnostic(inductiveParseError: error, node: node))
            return nil
        }
    }

    static func spine(parsed: KeyPathLiteralParsingOutput, namespace: String) -> ExprSyntax {
        let exprInput = InductiveKeyPathExprBuildInput(
            rootType: parsed.rootType,
            components: parsed.components,
            namespace: namespace,
            isFreestanding: true
        )
        do {
            return try InductiveKeyPathExprBuildPass().run(exprInput).expr
        } catch {
            return ExprSyntax.fatalErrorPlaceholder
        }
    }
}

extension Diagnostic {
    /// Maps a `KeyPathLiteralParsingPass` error onto the shared `#inductive*` diagnostics.
    init(inductiveParseError error: GADTPassError, node: some SyntaxProtocol) {
        switch error {
            case .missingArgument, .wrongAttachmentKind:
                self.init(node: node, message: InductiveDiagnostic.requiresKeyPathLiteral)
            case let .unexpectedShape(_, detail) where detail.contains("explicit root type"):
                self.init(node: node, message: InductiveDiagnostic.requiresExplicitRootType, highlights: [])
            case let .unexpectedShape(_, detail):
                let raw = detail.hasPrefix("unsupported component '")
                    ? String(detail.dropFirst("unsupported component '".count).dropLast())
                    : detail
                self.init(node: node, message: InductiveDiagnostic.unsupportedComponent(raw))
        }
    }
}
