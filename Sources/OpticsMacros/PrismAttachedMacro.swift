import InductiveCasePathSyntax
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

// MARK: - PrismAttachedDiagnostic

enum PrismAttachedDiagnostic: DiagnosticMessage {
    case mustBeAttachedToEnum

    var message: String {
        switch self {
            case .mustBeAttachedToEnum:
                "@Prism can only be applied to an enum"
        }
    }

    var diagnosticID: MessageID {
        switch self {
            case .mustBeAttachedToEnum:
                MessageID(domain: "PrismAttachedMacro", id: "mustBeAttachedToEnum")
        }
    }

    var severity: DiagnosticSeverity {
        .error
    }
}

// MARK: - PrismAttachedMacro

public struct PrismAttachedMacro: ExtensionMacro, MemberMacro {
    // MARK: ExtensionMacro — Layer 1: CasePathable conformance

    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo _: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        guard let enumDecl = declaration.as(EnumDeclSyntax.self) else {
            context.diagnose(Diagnostic(node: node, message: PrismAttachedDiagnostic.mustBeAttachedToEnum))
            return []
        }

        let cases = collectCases(from: enumDecl)
        return try [ExtensionDeclSyntax(casePathable: cases, conformingTo: type)]
    }

    // MARK: MemberMacro — Layer 2: {CaseName}Hop enums + {CaseName}Path structs + _{CaseName}Prism witnesses

    public static func expansion(
        of node: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        conformingTo _: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        guard let enumDecl = declaration.as(EnumDeclSyntax.self) else {
            context.diagnose(Diagnostic(node: node, message: PrismAttachedDiagnostic.mustBeAttachedToEnum))
            return []
        }

        let typeName = enumDecl.name.text
        let cases = collectCases(from: enumDecl)
        var result: [DeclSyntax] = []
        for c in cases {
            // Zero-byte hop token enum: `public enum {CaseName}Hop {}`
            let hopDecl = EnumDeclSyntax(
                modifiers: DeclModifierListSyntax([
                    DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space)),
                ]),
                name: .identifier("\(c.name.upperCamelCased)Hop"),
                memberBlock: MemberBlockSyntax(members: MemberBlockItemListSyntax([]))
            )
            result.append(DeclSyntax(hopDecl))
            // DependentTypes-conforming path struct: `public struct {CaseName}Path: DependentTypes`
            result.append(DeclSyntax(StructDeclSyntax(casePathStruct: c, typeName: typeName)))
            // PrismExtract static witness: `public enum _{CaseName}Prism: PrismExtract { ... }`
            result.append(DeclSyntax(EnumDeclSyntax(prismExtractWitness: c, typeName: typeName)))
        }
        return result
    }
}

// MARK: - Case collection

extension PrismAttachedMacro {
    private static func collectCases(from enumDecl: EnumDeclSyntax) -> [CaseInfo] {
        var result: [CaseInfo] = []
        for member in enumDecl.memberBlock.members {
            guard let caseDecl = member.decl.as(EnumCaseDeclSyntax.self) else { continue }
            for element in caseDecl.elements {
                let name = element.name.text
                let params: [EnumCaseParameterSyntax] = element.parameterClause
                    .map { Array($0.parameters) } ?? []
                let paramCount = params.count
                let valueType: String = switch paramCount {
                    case 0:
                        "Void"
                    case 1:
                        params[0].type.trimmedDescription
                    default:
                        "(" + params.map(\.type.trimmedDescription).joined(separator: ", ") + ")"
                }
                result.append(CaseInfo(name: name, valueType: valueType, paramCount: paramCount))
            }
        }
        return result
    }
}
