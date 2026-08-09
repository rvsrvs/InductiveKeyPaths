import GADTMacroPasses
import InductiveKeyPathSyntax
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

// MARK: - LensAttachedDiagnostic

enum LensAttachedDiagnostic: DiagnosticMessage {
    case requiresRootKeyPathArgument
    case requiresExplicitRootType
    case mustBeAttachedToStruct
    case unsupportedComponent(String)
    case readOnlyMustBeLiteral

    var message: String {
        switch self {
            case .requiresRootKeyPathArgument:
                #"@Lens requires a keyPath: argument, e.g. @Lens(keyPath: \Root.property)"#
            case .requiresExplicitRootType:
                #"@Lens requires an explicit root type — use \Root.property or @Lens<Root>(keyPath: \.property)"#
            case .mustBeAttachedToStruct:
                "@Lens can only be applied to a struct"
            case let .unsupportedComponent(raw):
                "@Lens does not support '\(raw)' — only stored-property access is supported in v1"
            case .readOnlyMustBeLiteral:
                "@Lens readOnly: must be a boolean literal (true or false)"
        }
    }

    var diagnosticID: MessageID {
        switch self {
            case .requiresRootKeyPathArgument:
                MessageID(domain: "LensAttachedMacro", id: "requiresRootKeyPathArgument")
            case .requiresExplicitRootType:
                MessageID(domain: "LensAttachedMacro", id: "requiresExplicitRootType")
            case .mustBeAttachedToStruct:
                MessageID(domain: "LensAttachedMacro", id: "mustBeAttachedToStruct")
            case .unsupportedComponent:
                MessageID(domain: "LensAttachedMacro", id: "unsupportedComponent")
            case .readOnlyMustBeLiteral:
                MessageID(domain: "LensAttachedMacro", id: "readOnlyMustBeLiteral")
        }
    }

    var severity: DiagnosticSeverity {
        .error
    }
}

// MARK: - LensAttachedMacro

public struct LensAttachedMacro: ExtensionMacro, MemberMacro {
    // MARK: ExtensionMacro

    // swiftlint:disable:next function_body_length
    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo _: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        // L1 — attachment validation
        let validationPass = LensAttachmentValidationPass()
        let validationInput = LensAttachmentValidationInput(attribute: node, declaration: declaration)
        guard (try? validationPass.run(validationInput)) != nil else {
            context.diagnose(Diagnostic(node: node, message: LensAttachedDiagnostic.mustBeAttachedToStruct))
            return []
        }

        // L2 — argument parsing
        let argPass = LensArgumentParsingPass()
        let argInput = LensArgumentParsingInput(attribute: node)
        let argOutput: LensArgumentParsingOutput
        do {
            argOutput = try argPass.run(argInput)
        } catch {
            // `argPass` uses throws(GADTPassError); `error` is statically GADTPassError here.
            let diagnostic = Self.diagnostic(from: error, node: node)
            context.diagnose(diagnostic)
            return []
        }

        // L3 — hop type declarations
        let hopPass = HopTypeDeclarationPass()
        let hopInput = HopTypeDeclarationInput(rootType: argOutput.rootType, components: argOutput.components)
        let hopOutput: HopTypeDeclarationOutput
        do {
            hopOutput = try hopPass.run(hopInput)
        } catch {
            context.diagnose(Diagnostic(node: node, message: LensPassError(error)))
            return []
        }

        // L4 — GADT spine expression
        let exprPass = InductiveKeyPathExprBuildPass()
        let exprInput = InductiveKeyPathExprBuildInput(
            rootType: argOutput.rootType,
            components: argOutput.components,
            namespace: argOutput.namespace
        )
        let exprOutput: InductiveKeyPathExprBuildOutput
        do {
            exprOutput = try exprPass.run(exprInput)
        } catch {
            context.diagnose(Diagnostic(node: node, message: LensPassError(error)))
            return []
        }

        // L5 — extension emission
        let extPass = LensExtensionEmissionPass()
        let extInput = LensExtensionEmissionInput(
            extendedType: TypeSyntax(type.trimmed),
            hopDecls: hopOutput.hopDecls,
            valueExpr: exprOutput.expr
        )
        let extOutput: LensExtensionEmissionOutput
        do {
            extOutput = try extPass.run(extInput)
        } catch {
            context.diagnose(Diagnostic(node: node, message: LensPassError(error)))
            return []
        }

        return [extOutput.extensionDecl]
    }

    // MARK: MemberMacro

    public static func expansion(
        of _: AttributeSyntax,
        providingMembersOf _: some DeclGroupSyntax,
        conformingTo _: [TypeSyntax],
        in _: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        []
    }
}

// MARK: - Error → diagnostic mapping

extension LensAttachedMacro {
    /// Maps a `GADTPassError` from L2 to the corresponding `Diagnostic`.
    ///
    /// The `readOnly:` shape error is targeted to the specific argument expression (preserving
    /// the source-location arrow in the diagnostic output); all other errors are targeted to the
    /// whole `@Lens(…)` attribute node. This mapping keeps the diagnostic enum as the single source
    /// of message strings visible to the end user.
    static func diagnostic(from error: GADTPassError, node: AttributeSyntax) -> Diagnostic {
        switch error {
            case .wrongAttachmentKind:
                return Diagnostic(node: node, message: LensAttachedDiagnostic.mustBeAttachedToStruct)
            case .missingArgument:
                return Diagnostic(node: node, message: LensAttachedDiagnostic.requiresRootKeyPathArgument)
            case let .unexpectedShape(_, detail) where detail.contains("root type"):
                return Diagnostic(node: node, message: LensAttachedDiagnostic.requiresExplicitRootType)
            case let .unexpectedShape(_, detail) where detail.contains("readOnly"):
                // Point the diagnostic at the non-literal readOnly: argument expression,
                // matching the pre-pass behaviour where the node was `readOnlyArg.expression`.
                if let args = node.arguments?.as(LabeledExprListSyntax.self),
                   let readOnlyArg = args.first(where: { $0.label?.text == "readOnly" })
                {
                    return Diagnostic(
                        node: Syntax(readOnlyArg.expression),
                        message: LensAttachedDiagnostic.readOnlyMustBeLiteral
                    )
                }
                return Diagnostic(node: node, message: LensAttachedDiagnostic.readOnlyMustBeLiteral)
            case let .unexpectedShape(_, detail):
                // Extract the component name from "unsupported component 'X'"
                let raw = detail.hasPrefix("unsupported component '")
                    ? String(detail.dropFirst("unsupported component '".count).dropLast())
                    : detail
                return Diagnostic(node: node, message: LensAttachedDiagnostic.unsupportedComponent(raw))
        }
    }
}

// MARK: - LensPassError

/// Wraps a `GADTPassError` as a `DiagnosticMessage` for pass errors that do not
/// have a dedicated `LensAttachedDiagnostic` case (e.g. internal pass failures).
private struct LensPassError: DiagnosticMessage {
    let error: GADTPassError

    init(_ error: GADTPassError) {
        self.error = error
    }

    var message: String {
        error.description
    }

    var diagnosticID: MessageID {
        MessageID(domain: "LensAttachedMacro", id: "passError")
    }

    var severity: DiagnosticSeverity {
        .error
    }
}
