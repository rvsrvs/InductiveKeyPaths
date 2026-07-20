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
        guard let targetProtocol = extractTargetProtocol(from: enumDecl) else {
            context.diagnose(Diagnostic(node: node, message: GADTDiagnostic.noTargetProtocol))
            return []
        }
        let enumGenericParams = extractEnumGenericParams(from: enumDecl)
        let cases = collectGADTCases(from: enumDecl)
        return cases.map { c in
            DeclSyntax(
                stringLiteral: makeStructDecl(
                    for: c,
                    targetProtocol: targetProtocol,
                    enumGenericParams: enumGenericParams
                )
            )
        }
    }

    // MARK: ExtensionMacro — deprecation extension on the enum

    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf _: some TypeSyntaxProtocol,
        conformingTo _: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        guard let enumDecl = declaration.as(EnumDeclSyntax.self) else {
            context.diagnose(Diagnostic(node: node, message: GADTDiagnostic.mustBeAttachedToEnum))
            return []
        }
        guard extractTargetProtocol(from: enumDecl) != nil else {
            return []
        }
        let access = extractAccess(from: enumDecl)
        let enumName = enumDecl.name.text
        let cases = collectGADTCases(from: enumDecl)
        let deprecatedMembers = cases.map { c -> String in
            let paramList = c.params.isEmpty
                ? ""
                : "_ value: (\(c.params.map(\.type).joined(separator: ", ")))"
            return "    \(access)static func \(c.name)(\(paramList)) -> Never { fatalError(\"Use struct constructors instead of enum cases\") }"
        }.joined(separator: "\n")
        let body = deprecatedMembers.isEmpty ? "" : "\n\(deprecatedMembers)\n"
        let src = """
        extension \(enumName) {
            // @GADT: the case constructors below are deprecated in favour of the generated peer structs.
            // Use the struct constructors (e.g. Cons(...), Empty(...)) rather than switch-on-enum.
            @available(*, deprecated, message: "Use the struct constructors instead of enum cases")\(body)}
        """
        let extSrc: DeclSyntax = "\(raw: src)"
        if let e = extSrc.as(ExtensionDeclSyntax.self) {
            return [e]
        }
        return []
    }
}

// MARK: - Private helpers

private let gadtSystemProtocols: Set = [
    "Sendable", "Hashable", "Equatable", "Comparable",
    "Codable", "Encodable", "Decodable",
    "CustomStringConvertible", "AnyObject", "Error",
]

/// Extracts the first non-system protocol name from the enum's inheritance clause.
private func extractTargetProtocol(from enumDecl: EnumDeclSyntax) -> String? {
    guard let clause = enumDecl.inheritanceClause else { return nil }
    return clause.inheritedTypes
        .map(\.type.trimmedDescription)
        .first { !gadtSystemProtocols.contains(baseName($0)) }
}

/// Extracts the base name from a potentially-parameterized type string, e.g. "Foo<A>" → "Foo".
private func baseName(_ type: String) -> String {
    String(type.prefix(while: { $0 != "<" && !$0.isWhitespace }).drop(while: \.isWhitespace))
}

/// Extracts the access modifier prefix (e.g. "public ") from the enum declaration.
private func extractAccess(from enumDecl: EnumDeclSyntax) -> String {
    let keyword = enumDecl.modifiers.first { mod in
        let t = mod.name.text
        return t == "public" || t == "open" || t == "package"
    }?.name.text
    return keyword.map { $0 + " " } ?? ""
}

/// Extracts the enum's generic parameter names (e.g. ["Root", "Value"] from `enum Foo<Root, Value>`).
private func extractEnumGenericParams(from enumDecl: EnumDeclSyntax) -> [String] {
    guard let clause = enumDecl.genericParameterClause else { return [] }
    return clause.parameters.map(\.name.text)
}

// MARK: - GADTCaseInfo

struct GADTCaseInfo {
    /// Original case name (camelCase).
    let name: String
    /// Struct name (PascalCase).
    let structName: String
    /// Parameters: (label, internalName, type, opaqueProtocol).
    /// `opaqueProtocol` is non-nil when the type is `some X` — it holds the base protocol name.
    let params: [GADTParam]
}

struct GADTParam {
    let label: String?
    let internalName: String
    let type: String
    /// When non-nil, this parameter's type is `some <opaqueProtocol>` and should become
    /// a generic type parameter with a conformance constraint.
    let opaqueProtocol: String?
}

/// Capitalises the first character of a string.
private func capitalised(_ s: String) -> String {
    guard let first = s.first else { return s }
    return first.uppercased() + s.dropFirst()
}

/// Collects GADT case info from an enum declaration.
private func collectGADTCases(from enumDecl: EnumDeclSyntax) -> [GADTCaseInfo] {
    var result: [GADTCaseInfo] = []
    for member in enumDecl.memberBlock.members {
        guard let caseDecl = member.decl.as(EnumCaseDeclSyntax.self) else { continue }
        for element in caseDecl.elements {
            let caseName = element.name.text
            let structName = capitalised(caseName)
            let rawParams: [EnumCaseParameterSyntax] = element.parameterClause
                .map { Array($0.parameters) } ?? []
            let params: [GADTParam] = rawParams.map { p in
                let firstName = p.firstName?.text
                let secondName = p.secondName?.text
                let internalName = secondName ?? firstName ?? "_"
                let label: String? = firstName == "_" ? nil : firstName
                let typeStr = p.type.trimmedDescription
                let opaqueProto = extractOpaqueProtocol(from: p.type)
                return GADTParam(
                    label: label,
                    internalName: internalName,
                    type: typeStr,
                    opaqueProtocol: opaqueProto
                )
            }
            result.append(GADTCaseInfo(name: caseName, structName: structName, params: params))
        }
    }
    return result
}

/// Checks if a TypeSyntax node is `some X` or `some X<...>` and returns the base protocol name.
private func extractOpaqueProtocol(from type: TypeSyntax) -> String? {
    // SomeOrAnyTypeSyntax wraps `some Foo` or `any Foo`
    guard let someAny = type.as(SomeOrAnyTypeSyntax.self),
          someAny.someOrAnySpecifier.text == "some" else { return nil }
    return baseName(someAny.constraint.trimmedDescription)
}

// MARK: - Struct code generation

/// Builds the full struct declaration string for one GADT case.
private func makeStructDecl(
    for caseInfo: GADTCaseInfo,
    targetProtocol: String,
    enumGenericParams: [String]
) -> String {
    // Build the generic parameter list:
    //   - first: all enum-level params (e.g. Root, Value)
    //   - then: any opaque-type params introduced by `some Protocol` associated values
    //
    // Where-clause generation for `some Protocol<Arg>` associated types is intentionally
    // deferred: the macro cannot inspect the protocol's associated-type names syntactically.
    // The generated #warning stub prompts the user to add any needed where constraints.
    var genericParams: [String] = enumGenericParams

    for param in caseInfo.params {
        guard let proto = param.opaqueProtocol else { continue }
        let paramName = capitalised(param.internalName)
        if !genericParams.contains(where: { baseName($0) == paramName }) {
            genericParams.append("\(paramName): \(proto)")
        }
    }

    let genericParamDecl: String = genericParams.isEmpty
        ? ""
        : "<\(genericParams.joined(separator: ", "))>"

    // Build stored properties.
    var properties: [String] = []
    for param in caseInfo.params {
        let propType: String = if param.opaqueProtocol != nil {
            // Replace `some Proto<...>` with the generated generic parameter name.
            capitalised(param.internalName)
        } else {
            param.type
        }
        let propName = param.label ?? param.internalName
        properties.append("    let \(propName): \(propType)")
    }

    let propsBlock: String = properties.isEmpty
        ? ""
        : "\n" + properties.joined(separator: "\n") + "\n    \n"

    let targetProtoBase = baseName(targetProtocol)

    return """
    struct \(caseInfo.structName)\(genericParamDecl): \(targetProtoBase) {
    \(propsBlock)    #warning("Implement \(targetProtoBase) conformance on \(caseInfo.structName)")
    }
    """
}
