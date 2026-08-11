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
        // fatalError() returns Never, satisfying any type requirement without causing
        // recursive macro expansion (which returning the original macro call would).
        let placeholder = ExprSyntax.fatalErrorPlaceholder

        // I1 — key-path literal parsing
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

        // I2 — GADT spine expression build (IIFE form for freestanding macro)
        // Bare `#inductive(_:)` is read-only across the algebra (D2); the writable opt-in is the
        // separate `#inductiveWritable` term-former backed by ``InductiveWritableMacro``.
        // The IIFE builder wraps the spine in a closure so `_H0`/`_H1`/… struct names are
        // scoped to the call site and do not collide across multiple `#inductive` usages in
        // the same file. Hop IDs are derived via `DependentHop` associated-type chaining,
        // which requires no macro-time knowledge of intermediate types.
        return ExprSyntax(
            inductiveKeyPathIIFE: parseOutput.rootType,
            components: parseOutput.components,
            namespace: "InductiveKeyPath"
        )
    }
}
