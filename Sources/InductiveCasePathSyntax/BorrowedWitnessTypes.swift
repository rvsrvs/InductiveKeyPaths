import SwiftSyntax

// MARK: - AssociatedTypeInfo

public struct AssociatedTypeInfo {
    public let name: String
    public let constraints: String?
    public let defaultType: String?

    public var paramDecl: String {
        var s = name
        if let c = constraints {
            s += ": \(c)"
        }
        if let d = defaultType {
            s += " = \(d)"
        }
        return s
    }
}

// MARK: - PropertyRequirement

public struct PropertyRequirement {
    public let name: String
    public let returnType: String
    public let isMutable: Bool
    public let node: VariableDeclSyntax
}

// MARK: - FunctionParam

public struct FunctionParam {
    public let externalLabel: String?
    public let internalName: String
    public let type: String

    public var callSiteArg: String {
        if let label = externalLabel {
            "\(label): \(internalName)"
        } else {
            internalName
        }
    }

    public var forwardingParamDecl: String {
        if let label = externalLabel {
            "\(label) \(internalName): \(type)"
        } else {
            "_ \(internalName): \(type)"
        }
    }

    init(syntax p: FunctionParameterSyntax) {
        let first = p.firstName.text
        self.externalLabel = first == "_" ? nil : first
        self.internalName = p.secondName?.text ?? first
        self.type = p.type.trimmedDescription
    }

    static func subscriptLabelSuffix(_ p: FunctionParameterSyntax) -> String {
        let first = p.firstName.text
        return first == "_" ? (p.secondName?.text ?? "index") : first
    }
}

// MARK: - FunctionRequirement

public struct FunctionRequirement {
    public let name: String
    public let params: [FunctionParam]
    public let returnType: String
    public let throwsText: String?
    public let node: FunctionDeclSyntax

    public var isThrowing: Bool {
        throwsText != nil
    }

    public var vtableSlotType: String {
        let paramTypes = (["UnsafeRawPointer"] + params.map(\.type)).joined(separator: ", ")
        let throwsStr = throwsText.map { " \($0)" } ?? ""
        return "(\(paramTypes))\(throwsStr) -> \(returnType)"
    }

    public var vtableClosureBody: String {
        let closureParams = (["ptr"] + params.map(\.internalName)).joined(separator: ", ")
        let callArgs = params.map(\.callSiteArg).joined(separator: ", ")
        let tryPrefix = isThrowing ? "try " : ""
        return "{ \(closureParams) in \(tryPrefix)UnsafePointer<Self>(OpaquePointer(ptr)).pointee.\(name)(\(callArgs)) }"
    }

    public var forwardingMethodDecl: String {
        let paramDecls = params.map(\.forwardingParamDecl).joined(separator: ", ")
        let throwsClause = throwsText.map { " \($0)" } ?? ""
        let tryPrefix = isThrowing ? "try " : ""
        let extraArgs = params.isEmpty ? "" : ", " + params.map(\.internalName).joined(separator: ", ")
        return "func \(name)(\(paramDecls))\(throwsClause) -> \(returnType) { \(tryPrefix)_vtable.\(name)(_ptr\(extraArgs)) }"
    }
}

// MARK: - SubscriptRequirement

public struct SubscriptRequirement {
    public let slotName: String
    public let labelSuffix: String
    public let params: [FunctionParam]
    public let returnType: String
    public let isMutable: Bool
    public let node: SubscriptDeclSyntax

    public var getterClosureBody: String {
        let closureParams = (["ptr"] + params.map(\.internalName)).joined(separator: ", ")
        let callArgs = params.map(\.callSiteArg).joined(separator: ", ")
        return "{ \(closureParams) in UnsafePointer<Self>(OpaquePointer(ptr)).pointee[\(callArgs)] }"
    }

    public var mutableGetterClosureBody: String {
        let closureParams = (["ptr"] + params.map(\.internalName)).joined(separator: ", ")
        let callArgs = params.map(\.callSiteArg).joined(separator: ", ")
        return "{ \(closureParams) in UnsafeMutablePointer<Self>(OpaquePointer(ptr)).pointee[\(callArgs)] }"
    }

    public var mutableSetterClosureBody: String {
        let closureParams = (["ptr"] + params.map(\.internalName) + ["newValue"]).joined(separator: ", ")
        let callArgs = params.map(\.callSiteArg).joined(separator: ", ")
        return "{ \(closureParams) in UnsafeMutablePointer<Self>(OpaquePointer(ptr)).pointee[\(callArgs)] = newValue }"
    }
}

// MARK: - CollectedRequirements

public struct CollectedRequirements {
    public let properties: [PropertyRequirement]
    public let functions: [FunctionRequirement]
    public let subscripts: [SubscriptRequirement]
    public let skippedGenerics: [(name: String, node: FunctionDeclSyntax)]
    public let skippedStatics: [(name: String, node: VariableDeclSyntax)]
    public let initRequirements: [InitializerDeclSyntax]
    public let asyncFunctions: [(name: String, node: FunctionDeclSyntax)]
    public let inoutFunctions: [(name: String, node: FunctionDeclSyntax)]

    public var mutableProperties: [PropertyRequirement] {
        properties.filter(\.isMutable)
    }

    public var mutableSubscripts: [SubscriptRequirement] {
        subscripts.filter(\.isMutable)
    }

    public var hasMutableRequirements: Bool {
        !mutableProperties.isEmpty || !mutableSubscripts.isEmpty
    }
}

// MARK: - WhereClauseInfo

public struct WhereClauseInfo {
    public let structWhere: String
    public let selfConstraints: [String]
}
