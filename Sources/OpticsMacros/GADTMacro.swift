import InductiveCasePathSyntax
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxMacros

// MARK: - GADTDiagnostic

enum GADTDiagnostic: DiagnosticMessage {
    case mustBeAttachedToEnum
    case noTargetProtocol

    var message: String {
        switch self {
            case .mustBeAttachedToEnum:
                "@GADT can only be applied to an enum"
            case .noTargetProtocol:
                "@GADT: the enum's inheritance clause must contain at least one non-system protocol"
        }
    }

    var diagnosticID: MessageID {
        switch self {
            case .mustBeAttachedToEnum:
                MessageID(domain: "GADTMacro", id: "mustBeAttachedToEnum")
            case .noTargetProtocol:
                MessageID(domain: "GADTMacro", id: "noTargetProtocol")
        }
    }

    var severity: DiagnosticSeverity {
        .error
    }
}

// MARK: - GADTMacro

/// Generates GADT-style peer structs for each enum case.
public struct GADTMacro: PeerMacro, ExtensionMacro {
    // MARK: PeerMacro — one struct per enum case

    public static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        guard let enumDecl = declaration.as(EnumDeclSyntax.self) else {
            context.diagnose(Diagnostic(node: node, message: GADTDiagnostic.mustBeAttachedToEnum))
            return []
        }
        guard let targetProtocol = enumDecl.gadtTargetProtocol else {
            context.diagnose(Diagnostic(node: node, message: GADTDiagnostic.noTargetProtocol))
            return []
        }
        let enumGenericParams = enumDecl.gadtGenericParams
        let extraConformances = enumDecl.gadtExtraConformances
        let accessKeyword = enumDecl.gadtAccessKeyword
        return enumDecl.gadtCases.map { c in
            "\(raw: String(gadtPeer: c, targetProtocol: targetProtocol, extraConformances: extraConformances, enumGenericParams: enumGenericParams, accessKeyword: accessKeyword))"
        }
    }

    // MARK: ExtensionMacro — deprecation extension on the enum

    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo _: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        guard let enumDecl = declaration.as(EnumDeclSyntax.self) else {
            context.diagnose(Diagnostic(node: node, message: GADTDiagnostic.mustBeAttachedToEnum))
            return []
        }
        guard enumDecl.gadtTargetProtocol != nil else {
            return []
        }
        // Use the compiler-supplied qualified type rather than the bare enum name so
        // that the generated extension resolves correctly when the enum is nested.
        let src = String(
            gadtDeprecationExtension: enumDecl.gadtCases,
            enumName: type.trimmedDescription,
            accessKeyword: enumDecl.gadtAccessKeyword
        )
        let extSrc: DeclSyntax = "\(raw: src)"
        if let e = extSrc.as(ExtensionDeclSyntax.self) {
            return [e]
        }
        return []
    }
}
