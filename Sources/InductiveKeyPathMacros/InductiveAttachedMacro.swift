import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

// MARK: - InductiveAttachedDiagnostic

enum InductiveAttachedDiagnostic: DiagnosticMessage {
    case requiresKeyPathArgument
    case requiresExplicitRootType
    case mustBeAttachedToStruct

    var message: String {
        switch self {
        case .requiresKeyPathArgument:
            return #"@Inductive requires a keyPath: argument, e.g. @Inductive(keyPath: \Root.property)"#
        case .requiresExplicitRootType:
            return #"@Inductive requires an explicit root type, e.g. \Root.property not \.property"#
        case .mustBeAttachedToStruct:
            return "@Inductive can only be applied to a struct"
        }
    }

    var diagnosticID: MessageID {
        switch self {
        case .requiresKeyPathArgument:
            return MessageID(domain: "InductiveAttachedMacro", id: "requiresKeyPathArgument")
        case .requiresExplicitRootType:
            return MessageID(domain: "InductiveAttachedMacro", id: "requiresExplicitRootType")
        case .mustBeAttachedToStruct:
            return MessageID(domain: "InductiveAttachedMacro", id: "mustBeAttachedToStruct")
        }
    }

    var severity: DiagnosticSeverity { .error }
}

// MARK: - InductiveAttachedMacro

public struct InductiveAttachedMacro: ExtensionMacro {
    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        guard declaration.as(StructDeclSyntax.self) != nil else {
            context.diagnose(Diagnostic(node: node, message: InductiveAttachedDiagnostic.mustBeAttachedToStruct))
            return []
        }

        guard let args = node.arguments?.as(LabeledExprListSyntax.self),
              let kpArg = args.first(where: { $0.label?.text == "keyPath" }),
              let kpExpr = kpArg.expression.as(KeyPathExprSyntax.self)
        else {
            context.diagnose(Diagnostic(node: node, message: InductiveAttachedDiagnostic.requiresKeyPathArgument))
            return []
        }

        guard kpExpr.root != nil else {
            context.diagnose(Diagnostic(node: node, message: InductiveAttachedDiagnostic.requiresExplicitRootType))
            return []
        }

        return try [ExtensionDeclSyntax](
            dependentTypesConformance: kpExpr,
            providingExtensionsOf: type
        )
    }
}

// MARK: - [ExtensionDeclSyntax] builder (§4.4.2: multi-arg → init on return type)

extension Array where Element == ExtensionDeclSyntax {
    init(
        dependentTypesConformance kpExpr: KeyPathExprSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol
    ) throws {
        self = [
            try ExtensionDeclSyntax("""
                extension \(type.trimmed): DependentTypes {
                    #keypath("value", \(kpExpr.trimmed), access: .public, static: true)
                    var next: D.Next.Type { D.Next.self }
                }
                """)
        ]
    }
}
