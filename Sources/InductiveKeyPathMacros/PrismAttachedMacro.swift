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

// MARK: - PrismCaseInfo

private struct PrismCaseInfo {
    let name: String
    let valueType: String
    let paramCount: Int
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

        let typeName = enumDecl.name.text
        let cases = collectCases(from: enumDecl)
        let allCasePathsBody = cases
            .map { generateAllCasePathsProperty(typeName: typeName, caseInfo: $0) }
            .joined(separator: "\n")

        return try [ExtensionDeclSyntax("""
        extension \(type.trimmed): CasePathable {
            public struct AllCasePaths {
        \(raw: allCasePathsBody)
            }
            public static var allCasePaths: AllCasePaths { .init() }
        }
        """)]
    }

    // MARK: MemberMacro — Layer 2 + 3: Prisms enum

    public static func expansion(
        of _: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        conformingTo _: [TypeSyntax],
        in _: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        guard let enumDecl = declaration.as(EnumDeclSyntax.self) else {
            return []
        }

        let typeName = enumDecl.name.text
        let cases = collectCases(from: enumDecl)
        let prismsSource = generatePrismsEnum(typeName: typeName, cases: cases)
        let prismsDecl: DeclSyntax = "\(raw: prismsSource)"
        return [prismsDecl]
    }
}

// MARK: - Case collection

extension PrismAttachedMacro {
    private static func collectCases(from enumDecl: EnumDeclSyntax) -> [PrismCaseInfo] {
        var result: [PrismCaseInfo] = []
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
                result.append(PrismCaseInfo(name: name, valueType: valueType, paramCount: paramCount))
            }
        }
        return result
    }
}

// MARK: - Layer 1 code generation

extension PrismAttachedMacro {
    private static func generateAllCasePathsProperty(typeName: String, caseInfo: PrismCaseInfo) -> String {
        let embedClosure: String
        let extractStatement: String

        switch caseInfo.paramCount {
            case 0:
                embedClosure = "{ _ in .\(caseInfo.name) }"
                extractStatement = "if case .\(caseInfo.name) = $0 { return () }"
            case 1:
                embedClosure = "{ .\(caseInfo.name)($0) }"
                extractStatement = "if case let .\(caseInfo.name)(v) = $0 { return v }"
            default:
                let indices = Array(0 ..< caseInfo.paramCount)
                let tupleArgs = indices.map { "$0.\($0)" }.joined(separator: ", ")
                let bindVars = indices.map { tupleVar($0) }.joined(separator: ", ")
                let tupleReturn = "(" + indices.map { tupleVar($0) }.joined(separator: ", ") + ")"
                embedClosure = "{ .\(caseInfo.name)(\(tupleArgs)) }"
                extractStatement = "if case let .\(caseInfo.name)(\(bindVars)) = $0 { return \(tupleReturn) }"
        }

        return [
            "        public var \(caseInfo.name): AnyCasePath<\(typeName), \(caseInfo.valueType)> {",
            "            AnyCasePath(",
            "                embed: \(embedClosure),",
            "                extract: {",
            "                    \(extractStatement)",
            "                    return nil",
            "                }",
            "            )",
            "        }",
        ].joined(separator: "\n")
    }

    private static func tupleVar(_ index: Int) -> String {
        let letters = ["a", "b", "c", "d", "e", "f", "g", "h"]
        return index < letters.count ? letters[index] : "_v\(index)"
    }
}

// MARK: - Layer 2 + 3 code generation

extension PrismAttachedMacro {
    private static func generatePrismsEnum(typeName: String, cases: [PrismCaseInfo]) -> String {
        var lines = ["public enum Prisms {"]

        // Layer 2 — InductiveCasePath statics
        for c in cases {
            lines.append(
                "    public static let \(c.name): InductiveCasePath<\(typeName), Never, \(c.valueType)> ="
            )
            lines.append("        .leaf(\\\(typeName).Cases.\(c.name))")
        }

        lines.append("")

        // Layer 3 — PrismTypes node structs
        for c in cases {
            let nodeName = c.name.upperCamelCased + "Node"
            lines += [
                "    public struct \(nodeName): PrismTypes {",
                "        public typealias Root = \(typeName)",
                "        public typealias Predecessor = \(typeName)",
                "        public typealias Value = \(c.valueType)",
                "        public static var caseStep: CaseKeyPath<\(typeName), \(c.valueType)> {",
                "            \\\(typeName).Cases.\(c.name)",
                "        }",
                "        public static var components: [AnyKeyPath] { [caseStep] }",
                "    }",
            ]
        }

        lines.append("}")
        return lines.joined(separator: "\n")
    }
}
