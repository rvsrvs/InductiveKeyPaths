import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxMacros

// MARK: - InductiveDiagnostic

enum InductiveDiagnostic: DiagnosticMessage {
    case requiresKeyPathLiteral
    case requiresExplicitRootType
    case unsupportedComponent(String)

    var message: String {
        switch self {
        case .requiresKeyPathLiteral:
            return #"#inductive requires a key path literal, e.g. \GrandParent.parent1.base1.i"#
        case .requiresExplicitRootType:
            return #"#inductive requires an explicit root type, e.g. \GrandParent.parent1 not \.parent1"#
        case .unsupportedComponent(let raw):
            return "#inductive does not support '\(raw)' — only stored-property access is supported in v1"
        }
    }

    var diagnosticID: MessageID {
        switch self {
        case .requiresKeyPathLiteral:
            return MessageID(domain: "InductiveMacro", id: "requiresKeyPathLiteral")
        case .requiresExplicitRootType:
            return MessageID(domain: "InductiveMacro", id: "requiresExplicitRootType")
        case .unsupportedComponent:
            return MessageID(domain: "InductiveMacro", id: "unsupportedComponent")
        }
    }

    var severity: DiagnosticSeverity { .error }
}

// MARK: - InductiveMacro

public struct InductiveMacro: ExpressionMacro {
    public static func expansion(
        of node: some FreestandingMacroExpansionSyntax,
        in context: some MacroExpansionContext
    ) throws -> ExprSyntax {
        // fatalError() returns Never, satisfying any type requirement without causing
        // recursive macro expansion (which returning the original macro call would).
        let placeholder = ExprSyntax(stringLiteral: "fatalError()")

        guard node.arguments.count == 1,
              let kpExpr = node.arguments.first?.expression.as(KeyPathExprSyntax.self)
        else {
            context.diagnose(Diagnostic(node: node, message: InductiveDiagnostic.requiresKeyPathLiteral))
            return placeholder
        }

        guard let rootSyntax = kpExpr.root else {
            context.diagnose(Diagnostic(node: node, message: InductiveDiagnostic.requiresExplicitRootType, highlights: []))
            return placeholder
        }
        let rootType = rootSyntax.trimmedDescription

        var components: [String] = []
        for comp in kpExpr.components {
            guard let prop = comp.component.as(KeyPathPropertyComponentSyntax.self) else {
                context.diagnose(Diagnostic(
                    node: Syntax(comp),
                    message: InductiveDiagnostic.unsupportedComponent(comp.component.trimmedDescription)
                ))
                return ExprSyntax(stringLiteral: "fatalError()")
            }
            components.append(prop.declName.baseName.text)
        }
        guard !components.isEmpty else {
            context.diagnose(Diagnostic(node: node, message: InductiveDiagnostic.requiresKeyPathLiteral))
            return ExprSyntax(stringLiteral: "fatalError()")
        }

        return ExprSyntax(stringLiteral: generate(root: rootType, components: components))
    }
}

// MARK: - Code generation (shared with KeyPathDeclarationMacro)

extension InductiveMacro {
    /// Produces the `InductiveKeyPath(...)` expression string.
    ///
    /// - Parameters:
    ///   - root:       Explicit root type name for the outermost call. Pass `nil`
    ///                 for nested tail calls — root is inferred from the outer constraint.
    ///   - components: Remaining property-name segments to consume.
    static func generate(root: String?, components: [String]) -> String {
        precondition(!components.isEmpty)

        func kp(_ i: Int) -> String {
            if i == 0, let r = root { return "\\\(r).\(components[0])" }
            return "\\.\(components[i])"
        }

        switch components.count {
        case 1:
            return "InductiveKeyPath(keyPath: \(kp(0)))"
        case 2:
            return "InductiveKeyPath(\(kp(0)), \(kp(1)))"
        default:
            let tail = generate(root: nil, components: Array(components.dropFirst(1)))
            return "InductiveKeyPath(\(kp(0)), \(tail))"
        }
    }
}

// MARK: - KeyPathDeclarationDiagnostic

enum KeyPathDeclarationDiagnostic: DiagnosticMessage {
    case requiresNameAndKeyPath
    case requiresKeyPathLiteral
    case requiresExplicitRootType
    case unsupportedComponent(String)

    var message: String {
        switch self {
        case .requiresNameAndKeyPath:
            return #"#keypath requires a name string and a key path literal, e.g. #keypath("myPath", \Root.a.b)"#
        case .requiresKeyPathLiteral:
            return "#keypath requires a key path literal as its second argument"
        case .requiresExplicitRootType:
            return #"#keypath requires an explicit root type, e.g. \Root.a not \.a"#
        case .unsupportedComponent(let raw):
            return "#keypath does not support '\(raw)' — only stored-property access is supported in v1"
        }
    }

    var diagnosticID: MessageID {
        switch self {
        case .requiresNameAndKeyPath:
            return MessageID(domain: "KeyPathDeclarationMacro", id: "requiresNameAndKeyPath")
        case .requiresKeyPathLiteral:
            return MessageID(domain: "KeyPathDeclarationMacro", id: "requiresKeyPathLiteral")
        case .requiresExplicitRootType:
            return MessageID(domain: "KeyPathDeclarationMacro", id: "requiresExplicitRootType")
        case .unsupportedComponent:
            return MessageID(domain: "KeyPathDeclarationMacro", id: "unsupportedComponent")
        }
    }

    var severity: DiagnosticSeverity { .error }
}

// MARK: - KeyPathDeclarationMacro

public struct KeypathMacro: DeclarationMacro {
    public static func expansion(
        of node: some FreestandingMacroExpansionSyntax,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        let args = Array(node.arguments)

        guard args.count >= 2,
              let nameLit = args[0].expression.as(StringLiteralExprSyntax.self),
              let nameSegment = nameLit.segments.first?.as(StringSegmentSyntax.self)
        else {
            context.diagnose(Diagnostic(node: node, message: KeyPathDeclarationDiagnostic.requiresNameAndKeyPath))
            return []
        }
        let name = nameSegment.content.text

        guard let kpExpr = args[1].expression.as(KeyPathExprSyntax.self) else {
            context.diagnose(Diagnostic(node: node, message: KeyPathDeclarationDiagnostic.requiresKeyPathLiteral))
            return []
        }

        guard let rootSyntax = kpExpr.root else {
            context.diagnose(Diagnostic(node: node, message: KeyPathDeclarationDiagnostic.requiresExplicitRootType, highlights: []))
            return []
        }
        let rootType = rootSyntax.trimmedDescription

        var components: [String] = []
        for comp in kpExpr.components {
            guard let prop = comp.component.as(KeyPathPropertyComponentSyntax.self) else {
                context.diagnose(Diagnostic(
                    node: Syntax(comp),
                    message: KeyPathDeclarationDiagnostic.unsupportedComponent(comp.component.trimmedDescription)
                ))
                return []
            }
            components.append(prop.declName.baseName.text)
        }
        guard !components.isEmpty else {
            context.diagnose(Diagnostic(node: node, message: KeyPathDeclarationDiagnostic.requiresKeyPathLiteral))
            return []
        }

        let accessPrefix: String
        if let accessArg = args.first(where: { $0.label?.text == "access" }),
           let memberAccess = accessArg.expression.as(MemberAccessExprSyntax.self) {
            let caseName = memberAccess.declName.baseName.text
            accessPrefix = caseName == "internal" ? "" : "\(caseName) "
        } else {
            accessPrefix = ""
        }

        let isStatic = args.first(where: { $0.label?.text == "static" })
            .flatMap { $0.expression.as(BooleanLiteralExprSyntax.self) }
            .map { $0.literal.text == "true" } ?? false
        let bindingKeyword = isStatic ? "static let " : "let "

        let expr = InductiveMacro.generate(root: rootType, components: components)
        let decl: DeclSyntax = "\(raw: accessPrefix)\(raw: bindingKeyword)\(raw: name) = \(raw: expr)"
        return [decl]
    }
}
