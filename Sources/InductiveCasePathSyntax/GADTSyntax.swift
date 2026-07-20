import InductiveKeyPathSyntax
import SwiftSyntax

// MARK: - GADT data types

public struct GADTCaseInfo: Sendable {
    public let name: String
    public let structName: String
    public let params: [GADTParam]

    public init(name: String, structName: String, params: [GADTParam]) {
        self.name = name
        self.structName = structName
        self.params = params
    }
}

public struct GADTParam: Sendable {
    public let label: String?
    public let internalName: String
    public let type: String
    /// Non-nil when the parameter type is `some X` — holds the base protocol name.
    public let opaqueProtocol: String?

    public init(label: String?, internalName: String, type: String, opaqueProtocol: String?) {
        self.label = label
        self.internalName = internalName
        self.type = type
        self.opaqueProtocol = opaqueProtocol
    }
}

// MARK: - String + GADT

private let gadtSystemProtocols: Set = [
    "Sendable", "Hashable", "Equatable", "Comparable",
    "Codable", "Encodable", "Decodable",
    "CustomStringConvertible", "AnyObject", "Error",
]

public extension String {
    /// Strips generic parameters from a type string: `"Foo<A>"` → `"Foo"`.
    var gadtBaseName: String {
        String(prefix(while: { $0 != "<" && !$0.isWhitespace }).drop(while: \.isWhitespace))
    }
}

// MARK: - TypeSyntax + GADT

public extension TypeSyntax {
    /// Returns the base protocol name if this is a `some X` type, nil otherwise.
    var gadtOpaqueProtocol: String? {
        guard let someAny = self.as(SomeOrAnyTypeSyntax.self),
              someAny.someOrAnySpecifier.text == "some" else { return nil }
        return someAny.constraint.trimmedDescription.gadtBaseName
    }
}

// MARK: - EnumDeclSyntax + GADT

public extension EnumDeclSyntax {
    /// First non-system protocol from the inheritance clause, nil if none.
    var gadtTargetProtocol: String? {
        guard let clause = inheritanceClause else { return nil }
        return clause.inheritedTypes
            .map(\.type.trimmedDescription)
            .first { !gadtSystemProtocols.contains($0.gadtBaseName) }
    }

    /// Access keyword (`"public"`, `"package"`, etc.) or empty string.
    var gadtAccessKeyword: String {
        modifiers.first {
            let t = $0.name.text
            return t == "public" || t == "open" || t == "package"
        }?.name.text ?? ""
    }

    /// Enum-level generic parameter names (e.g. `["Root", "Value"]`).
    var gadtGenericParams: [String] {
        genericParameterClause.map { $0.parameters.map(\.name.text) } ?? []
    }

    /// All GADT case infos extracted from this enum declaration.
    var gadtCases: [GADTCaseInfo] {
        var result: [GADTCaseInfo] = []
        for member in memberBlock.members {
            guard let caseDecl = member.decl.as(EnumCaseDeclSyntax.self) else { continue }
            for element in caseDecl.elements {
                let caseName = element.name.text
                let rawParams: [EnumCaseParameterSyntax] = element.parameterClause
                    .map { Array($0.parameters) } ?? []
                let params: [GADTParam] = rawParams.map { p in
                    let firstName = p.firstName?.text
                    let secondName = p.secondName?.text
                    let internalName = secondName ?? firstName ?? "_"
                    let label: String? = firstName == "_" ? nil : firstName
                    return GADTParam(
                        label: label,
                        internalName: internalName,
                        type: p.type.trimmedDescription,
                        opaqueProtocol: p.type.gadtOpaqueProtocol
                    )
                }
                result.append(GADTCaseInfo(
                    name: caseName,
                    structName: caseName.upperCamelCased,
                    params: params
                ))
            }
        }
        return result
    }
}

// MARK: - String builders for GADT code generation

public extension String {
    /// Source text for one GADT peer struct declaration.
    init(gadtPeer caseInfo: GADTCaseInfo, targetProtocol: String, enumGenericParams: [String]) {
        var genericParams: [String] = enumGenericParams
        for param in caseInfo.params {
            guard let proto = param.opaqueProtocol else { continue }
            let pName = param.internalName.upperCamelCased
            if !genericParams.contains(where: { $0.gadtBaseName == pName }) {
                genericParams.append("\(pName): \(proto)")
            }
        }
        let genericParamDecl = genericParams.isEmpty
            ? ""
            : "<\(genericParams.joined(separator: ", "))>"
        var properties: [String] = []
        for param in caseInfo.params {
            let propType = param.opaqueProtocol != nil ? param.internalName.upperCamelCased : param.type
            let propName = param.label ?? param.internalName
            properties.append("    let \(propName): \(propType)")
        }
        let propsBlock = properties.isEmpty
            ? ""
            : "\n" + properties.joined(separator: "\n") + "\n    \n"
        let targetProtoBase = targetProtocol.gadtBaseName
        self = """
        struct \(caseInfo.structName)\(genericParamDecl): \(targetProtoBase) {
        \(propsBlock)    #warning("Implement \(targetProtoBase) conformance on \(caseInfo.structName)")
        }
        """
    }

    /// Source text for the deprecation extension on the original enum.
    init(gadtDeprecationExtension cases: [GADTCaseInfo], enumName: String, accessKeyword: String) {
        let access = accessKeyword.isEmpty ? "" : accessKeyword + " "
        let deprecatedMembers = cases.map { c -> String in
            let paramList = c.params.isEmpty
                ? ""
                : "_ value: (\(c.params.map(\.type).joined(separator: ", ")))"
            return "    \(access)static func \(c.name)(\(paramList)) -> Never { fatalError(\"Use struct constructors instead of enum cases\") }"
        }.joined(separator: "\n")
        let body = deprecatedMembers.isEmpty ? "" : "\n\(deprecatedMembers)\n"
        self = """
        extension \(enumName) {
            // @GADT: the case constructors below are deprecated in favour of the generated peer structs.
            // Use the struct constructors (e.g. Cons(...), Empty(...)) rather than switch-on-enum.
            @available(*, deprecated, message: "Use the struct constructors instead of enum cases")\(body)}
        """
    }
}
