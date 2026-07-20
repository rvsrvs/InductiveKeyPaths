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
    /// Non-nil when the parameter type is `some X<A, B>` — holds the primary assoc type arguments.
    /// Positionally maps to the enum's generic parameters for `where`-clause generation.
    public let opaqueTypeArgs: [String]?

    public init(
        label: String?,
        internalName: String,
        type: String,
        opaqueProtocol: String?,
        opaqueTypeArgs: [String]? = nil
    ) {
        self.label = label
        self.internalName = internalName
        self.type = type
        self.opaqueProtocol = opaqueProtocol
        self.opaqueTypeArgs = opaqueTypeArgs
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

    /// Strips leading `@attribute` tokens and whitespace from a type string.
    ///
    /// `"@unchecked Sendable"` → `"Sendable"`.
    /// Used before system-protocol checks so attributed conformances are not
    /// mistakenly treated as target protocols.
    var gadtStrippingAttributes: String {
        var s = self
        while s.hasPrefix("@") {
            // drop @word, then whitespace
            s = String(s.drop(while: { $0 != " " && $0 != "\t" }).drop(while: \.isWhitespace))
        }
        return s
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

    /// Returns the primary associated type arguments if this is a `some X<A, B>` type, nil otherwise.
    ///
    /// For `some InductiveKeyPathElement<Next, Value>` returns `["Next", "Value"]`.
    var gadtOpaqueTypeArgs: [String]? {
        guard let someAny = self.as(SomeOrAnyTypeSyntax.self),
              someAny.someOrAnySpecifier.text == "some" else { return nil }
        let constraintDesc = someAny.constraint.trimmedDescription
        guard let angleOpen = constraintDesc.firstIndex(of: "<"),
              let angleClose = constraintDesc.lastIndex(of: ">"),
              angleOpen < angleClose else { return nil }
        let argsText = constraintDesc[constraintDesc.index(after: angleOpen) ..< angleClose]
        return argsText.split(separator: ",").map { String(
            $0.drop(while: \.isWhitespace).reversed().drop(while: \.isWhitespace).reversed()
        ) }
    }
}

// MARK: - EnumDeclSyntax + GADT

public extension EnumDeclSyntax {
    /// First non-system protocol from the inheritance clause, nil if none.
    ///
    /// Attributed conformances (e.g. `@unchecked Sendable`) are recognised as
    /// system entries and skipped; only the bare protocol name is checked.
    var gadtTargetProtocol: String? {
        guard let clause = inheritanceClause else { return nil }
        return clause.inheritedTypes
            .map(\.type.trimmedDescription)
            .first {
                let bare = $0.gadtStrippingAttributes.gadtBaseName
                return !gadtSystemProtocols.contains(bare)
            }
    }

    /// All conformances from the inheritance clause except the target protocol.
    ///
    /// These are emitted verbatim on each generated peer struct so that
    /// `@unchecked Sendable`, `Equatable`, `Hashable`, etc. propagate from
    /// the enum declaration to every struct it produces.
    var gadtExtraConformances: [String] {
        guard let clause = inheritanceClause,
              let target = gadtTargetProtocol else { return [] }
        let targetBase = target.gadtBaseName
        return clause.inheritedTypes
            .map(\.type.trimmedDescription)
            .filter { entry in
                let bare = entry.gadtStrippingAttributes.gadtBaseName
                // keep everything that is NOT the target protocol
                return bare != targetBase
            }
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
                        opaqueProtocol: p.type.gadtOpaqueProtocol,
                        opaqueTypeArgs: p.type.gadtOpaqueTypeArgs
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

// MARK: - GADTPeerGenerics (helper for generic-param + where-clause assembly)

/// Assembled generic parameter declaration and where clause for a GADT peer struct.
private struct GADTPeerGenerics {
    /// Complete generic parameter clause, e.g. `<Root, Value, Tail: Proto>`, or `""`.
    let paramDecl: String
    /// Where clause with leading newline, e.g. `\n    where Tail.Root == Next`, or `""`.
    let whereClause: String

    /// Derives generic params and where-clause requirements from the case's opaque parameters.
    ///
    /// - For each `some P` param: adds `PascalName: P` to `genericParams`.
    /// - For each primary assoc type arg of `some P<A, B>` that is NOT in `enumGenericParams`
    ///   (a "free" type var): adds the arg as an unconstrained generic param and emits
    ///   `PascalName.<enumGenericParams[i]> == Arg` as a where-clause requirement.
    init(caseParams: [GADTParam], enumGenericParams: [String]) {
        var genericParams: [String] = enumGenericParams
        var whereClauses: [String] = []
        for param in caseParams {
            guard let proto = param.opaqueProtocol else { continue }
            let pName = param.internalName.upperCamelCased
            if !genericParams.contains(where: { $0.gadtBaseName == pName }) {
                genericParams.append("\(pName): \(proto)")
            }
            guard let typeArgs = param.opaqueTypeArgs else { continue }
            for (index, arg) in typeArgs.enumerated() {
                guard index < enumGenericParams.count else { break }
                guard !enumGenericParams.contains(arg) else { continue }
                if !genericParams.contains(where: { $0.gadtBaseName == arg }) {
                    genericParams.append(arg)
                }
                whereClauses.append("\(pName).\(enumGenericParams[index]) == \(arg)")
            }
        }
        paramDecl = genericParams.isEmpty ? "" : "<\(genericParams.joined(separator: ", "))>"
        whereClause = whereClauses.isEmpty ? "" : "\n    where \(whereClauses.joined(separator: ", "))"
    }
}

// MARK: - String builders for GADT code generation

public extension String {
    /// Source text for one GADT peer struct declaration.
    ///
    /// - Parameters:
    ///   - caseInfo: Parsed case data from `gadtCases`.
    ///   - targetProtocol: The first non-system protocol from the enum's inheritance clause.
    ///   - extraConformances: All other conformances from the enum's inheritance clause
    ///     (e.g. `@unchecked Sendable`, `Equatable`). Emitted verbatim before the target protocol.
    ///   - enumGenericParams: The enum's generic parameter names, used positionally to derive
    ///     associated-type names for `where`-clause generation on opaque type parameters.
    ///   - accessKeyword: The enum's access modifier (`"public"`, `"package"`, etc.) or `""`.
    init(
        gadtPeer caseInfo: GADTCaseInfo,
        targetProtocol: String,
        extraConformances: [String],
        enumGenericParams: [String],
        accessKeyword: String
    ) {
        let access = accessKeyword.isEmpty ? "" : accessKeyword + " "
        let generics = GADTPeerGenerics(caseParams: caseInfo.params, enumGenericParams: enumGenericParams)
        let properties = caseInfo.params.map { param -> String in
            let propType = param.opaqueProtocol != nil ? param.internalName.upperCamelCased : param.type
            return "    \(access)let \(param.label ?? param.internalName): \(propType)"
        }
        let propsBlock = properties.isEmpty
            ? ""
            : "\n" + properties.joined(separator: "\n") + "\n    \n"
        let targetProtoBase = targetProtocol.gadtBaseName
        let conformanceList = extraConformances.isEmpty
            ? targetProtoBase
            : extraConformances.joined(separator: ", ") + ", " + targetProtoBase
        self = """
        \(access)struct \(caseInfo.structName)\(generics.paramDecl): \(conformanceList)\(generics.whereClause) {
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
