import SwiftSyntax

private let systemProtocols: Set = [
    "Sendable", "Hashable", "Equatable", "Comparable",
    "Codable", "Encodable", "Decodable",
    "CustomStringConvertible", "AnyObject", "Error",
]

// MARK: - ProtocolDeclSyntax + BorrowedWitness

public extension ProtocolDeclSyntax {
    var borrowedWitnessAccessPrefix: String {
        let keyword = modifiers.first { mod in
            let t = mod.name.text
            return t == "public" || t == "open" || t == "package"
        }?.name.text
        return keyword.map { $0 + " " } ?? ""
    }

    var borrowedWitnessAssociatedTypes: [AssociatedTypeInfo] {
        memberBlock.members.compactMap { member in
            guard let assoc = member.decl.as(AssociatedTypeDeclSyntax.self) else { return nil }
            let constraints = assoc.inheritanceClause.map { clause in
                clause.inheritedTypes.map(\.type.trimmedDescription).joined(separator: " & ")
            }
            let defaultType = assoc.initializer?.value.trimmedDescription
            return AssociatedTypeInfo(name: assoc.name.text, constraints: constraints, defaultType: defaultType)
        }
    }

    var borrowedWitnessNonSystemParents: [String] {
        guard let inheritance = inheritanceClause else { return [] }
        return inheritance.inheritedTypes
            .map(\.type.trimmedDescription)
            .filter { !systemProtocols.contains($0) }
    }

    /// Collect protocol requirements active under `activeFlags` (see `BorrowedWitnessIfConfig`).
    /// Full-Swift expansion defaults to `[]` (`EMBEDDED_SWIFT` unset).
    // swiftlint:disable:next function_body_length
    func borrowedWitnessRequirements(activeFlags: Set<String> = []) -> CollectedRequirements {
        var properties: [PropertyRequirement] = []
        var functions: [FunctionRequirement] = []
        var subscripts: [SubscriptRequirement] = []
        var skippedGenerics: [(name: String, node: FunctionDeclSyntax)] = []
        var skippedStatics: [(name: String, node: VariableDeclSyntax)] = []
        var initRequirements: [InitializerDeclSyntax] = []
        var asyncFunctions: [(name: String, node: FunctionDeclSyntax)] = []
        var inoutFunctions: [(name: String, node: FunctionDeclSyntax)] = []

        // Walk active `#if` arms only (pure injectable evaluator; unknown conditions inactive).
        let decls = activeDeclsFromMemberBlock(memberBlock.members, activeFlags: activeFlags)
        for decl in decls {
            if let initDecl = decl.as(InitializerDeclSyntax.self) {
                initRequirements.append(initDecl)
                continue
            }
            if let varDecl = decl.as(VariableDeclSyntax.self) {
                collectVar(varDecl, into: &properties, skippedStatics: &skippedStatics)
                continue
            }
            if let funcDecl = decl.as(FunctionDeclSyntax.self) {
                collectFunc(
                    funcDecl,
                    into: &functions,
                    skippedGenerics: &skippedGenerics,
                    asyncFunctions: &asyncFunctions,
                    inoutFunctions: &inoutFunctions
                )
                continue
            }
            if let subDecl = decl.as(SubscriptDeclSyntax.self) {
                collectSubscript(subDecl, into: &subscripts)
                continue
            }
        }

        return CollectedRequirements(
            properties: properties,
            functions: functions,
            subscripts: subscripts,
            skippedGenerics: skippedGenerics,
            skippedStatics: skippedStatics,
            initRequirements: initRequirements,
            asyncFunctions: asyncFunctions,
            inoutFunctions: inoutFunctions
        )
    }

    func borrowedWitnessWhereClause() -> WhereClauseInfo {
        guard let whereClause = genericWhereClause else {
            return WhereClauseInfo(structWhere: "", selfConstraints: [])
        }
        var structParts: [String] = []
        var selfConstraints: [String] = []
        for req in whereClause.requirements {
            let isSelfBased: Bool = switch req.requirement {
                case let .conformanceRequirement(c):
                    c.leftType.trimmedDescription == "Self"
                case let .sameTypeRequirement(s):
                    s.leftType.trimmedDescription == "Self"
                default:
                    req.requirement.trimmedDescription.hasPrefix("Self")
            }
            let reqStr = req.requirement.trimmedDescription
            if isSelfBased {
                selfConstraints.append(reqStr)
            } else {
                structParts.append(reqStr)
            }
        }
        let structWhere = structParts.isEmpty ? "" : "where \(structParts.joined(separator: ", "))"
        return WhereClauseInfo(structWhere: structWhere, selfConstraints: selfConstraints)
    }
}

// MARK: - Private helpers

private func collectVar(
    _ varDecl: VariableDeclSyntax,
    into properties: inout [PropertyRequirement],
    skippedStatics: inout [(name: String, node: VariableDeclSyntax)]
) {
    let isStatic = varDecl.modifiers.contains { $0.name.text == "static" || $0.name.text == "class" }
    for binding in varDecl.bindings {
        guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
              let typeAnnotation = binding.typeAnnotation else { continue }
        if isStatic {
            skippedStatics.append((name: name, node: varDecl))
            continue
        }
        let returnType = typeAnnotation.type.trimmedDescription
        let isMutable: Bool = if case let .accessors(list) = binding.accessorBlock?.accessors {
            list.contains { $0.accessorSpecifier.text == "set" }
        } else {
            false
        }
        properties.append(PropertyRequirement(name: name, returnType: returnType, isMutable: isMutable, node: varDecl))
    }
}

private func collectFunc(
    _ funcDecl: FunctionDeclSyntax,
    into functions: inout [FunctionRequirement],
    skippedGenerics: inout [(name: String, node: FunctionDeclSyntax)],
    asyncFunctions: inout [(name: String, node: FunctionDeclSyntax)],
    inoutFunctions: inout [(name: String, node: FunctionDeclSyntax)]
) {
    if funcDecl.genericParameterClause != nil {
        skippedGenerics.append((name: funcDecl.name.text, node: funcDecl))
        return
    }
    if funcDecl.signature.effectSpecifiers?.asyncSpecifier != nil {
        asyncFunctions.append((name: funcDecl.name.text, node: funcDecl))
        return
    }
    let rawParams = funcDecl.signature.parameterClause.parameters
    let hasInout = rawParams.contains { $0.type.trimmedDescription.hasPrefix("inout ") }
    if hasInout {
        inoutFunctions.append((name: funcDecl.name.text, node: funcDecl))
        return
    }
    let funcParams = rawParams.map { p -> FunctionParam in
        let first = p.firstName.text
        let second = p.secondName?.text
        let internalName = second ?? first
        let externalLabel: String? = first == "_" ? nil : first
        return FunctionParam(externalLabel: externalLabel, internalName: internalName, type: p.type.trimmedDescription)
    }
    let throwsText = funcDecl.signature.effectSpecifiers?.throwsClause?.trimmedDescription
    let returnType = funcDecl.signature.returnClause?.type.trimmedDescription ?? "Void"
    functions.append(FunctionRequirement(
        name: funcDecl.name.text,
        params: funcParams,
        returnType: returnType,
        throwsText: throwsText,
        node: funcDecl
    ))
}

private func collectSubscript(
    _ subDecl: SubscriptDeclSyntax,
    into subscripts: inout [SubscriptRequirement]
) {
    let rawParams = subDecl.parameterClause.parameters
    let funcParams = rawParams.map { p -> FunctionParam in
        let first = p.firstName.text
        let second = p.secondName?.text
        let internalName = second ?? first
        let externalLabel: String? = first == "_" ? nil : first
        return FunctionParam(externalLabel: externalLabel, internalName: internalName, type: p.type.trimmedDescription)
    }
    let returnType = subDecl.returnClause.type.trimmedDescription
    let isMutable: Bool = if case let .accessors(list) = subDecl.accessorBlock?.accessors {
        list.contains { $0.accessorSpecifier.text == "set" }
    } else {
        false
    }
    let firstParam = rawParams.first
    let labelSuffix: String
    if let p = firstParam {
        let first = p.firstName.text
        labelSuffix = first == "_" ? (p.secondName?.text ?? "index") : first
    } else {
        labelSuffix = "subscript"
    }
    subscripts.append(SubscriptRequirement(
        slotName: "subscript_\(labelSuffix)",
        labelSuffix: labelSuffix,
        params: funcParams,
        returnType: returnType,
        isMutable: isMutable,
        node: subDecl
    ))
}
