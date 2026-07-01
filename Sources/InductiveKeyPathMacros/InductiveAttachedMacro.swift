import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

// MARK: - InductiveAttachedDiagnostic

enum InductiveAttachedDiagnostic: DiagnosticMessage {
    case requiresKeyPathArgument
    case requiresExplicitRootType
    case mustBeAttachedToStruct
    case unsupportedComponent(String)
    case wrongNamesCount(expected: Int, got: Int)

    var message: String {
        switch self {
        case .requiresKeyPathArgument:
            return #"@Inductive requires a keyPath: argument, e.g. @Inductive(keyPath: \Root.property)"#
        case .requiresExplicitRootType:
            return #"@Inductive requires an explicit root type, e.g. \Root.property not \.property"#
        case .mustBeAttachedToStruct:
            return "@Inductive can only be applied to a struct"
        case .unsupportedComponent(let raw):
            return "@Inductive does not support '\(raw)' — only stored-property access is supported in v1"
        case .wrongNamesCount(let expected, let got):
            return "@Inductive(rootKeyPath:names:) requires exactly \(expected) name(s) — one per key path hop — but got \(got)"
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
        case .unsupportedComponent:
            return MessageID(domain: "InductiveAttachedMacro", id: "unsupportedComponent")
        case .wrongNamesCount:
            return MessageID(domain: "InductiveAttachedMacro", id: "wrongNamesCount")
        }
    }

    var severity: DiagnosticSeverity { .error }
}

// MARK: - InductiveAttachedMacro

public struct InductiveAttachedMacro: ExtensionMacro, MemberMacro {

    // MARK: ExtensionMacro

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

        guard let args = node.arguments?.as(LabeledExprListSyntax.self) else {
            context.diagnose(Diagnostic(node: node, message: InductiveAttachedDiagnostic.requiresKeyPathArgument))
            return []
        }

        guard let kpArg = args.first(where: {
                  $0.label?.text == "keyPath" || $0.label?.text == "rootKeyPath"
              }),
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

    // MARK: MemberMacro

    public static func expansion(
        of node: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        // Only handle rootKeyPath: — keyPath: needs no member generation.
        guard let args = node.arguments?.as(LabeledExprListSyntax.self),
              args.first(where: { $0.label?.text == "rootKeyPath" }) != nil
        else {
            return []
        }

        // Non-struct and missing-root errors are diagnosed by ExtensionMacro (single source
        // of truth). MemberMacro silently returns [] for those cases to avoid duplicates.
        guard declaration.as(StructDeclSyntax.self) != nil else { return [] }

        guard let kpArg = args.first(where: { $0.label?.text == "rootKeyPath" }),
              let kpExpr = kpArg.expression.as(KeyPathExprSyntax.self),
              let rootSyntax = kpExpr.root
        else {
            return []
        }
        let rootType = rootSyntax.trimmedDescription

        var components: [String] = []
        for comp in kpExpr.components {
            guard let prop = comp.component.as(KeyPathPropertyComponentSyntax.self) else {
                context.diagnose(Diagnostic(
                    node: Syntax(comp),
                    message: InductiveAttachedDiagnostic.unsupportedComponent(comp.component.trimmedDescription)
                ))
                return []
            }
            components.append(prop.declName.baseName.text)
        }
        guard !components.isEmpty else {
            context.diagnose(Diagnostic(node: node, message: InductiveAttachedDiagnostic.requiresKeyPathArgument))
            return []
        }

        let structNames: [String]
        if let namesArg = args.first(where: { $0.label?.text == "names" }),
           let arrayExpr = namesArg.expression.as(ArrayExprSyntax.self) {
            let parsed = arrayExpr.elements.compactMap { el -> String? in
                guard let lit = el.expression.as(StringLiteralExprSyntax.self),
                      let seg = lit.segments.first?.as(StringSegmentSyntax.self)
                else { return nil }
                return seg.content.text
            }
            guard parsed.count == components.count else {
                context.diagnose(Diagnostic(
                    node: node,
                    message: InductiveAttachedDiagnostic.wrongNamesCount(
                        expected: components.count,
                        got: parsed.count
                    )
                ))
                return []
            }
            structNames = parsed
        } else {
            structNames = components.map(\.upperCamelCased)
        }

        let aliasDecl: DeclSyntax = "public typealias Root = \(raw: rootType)"
        let structSource = generateNestedStructs(
            root: rootType,
            allComponents: components,
            structNames: structNames,
            depth: 0,
            indent: ""
        )
        let structDecl: DeclSyntax = "\(raw: structSource)"
        return [aliasDecl, structDecl]
    }
}

// MARK: - Nested struct hierarchy code generation

extension InductiveAttachedMacro {
    /// Recursively builds the source string for the nested `DependentTypes`-conforming
    /// struct at `depth`, properly indented relative to `indent`.
    ///
    /// Each struct declares `public static let value` for the prefix path ending at its
    /// hop and `var next: D.Next.Type { D.Next.self }`.  Structs above the leaf contain
    /// the next struct nested inside them.
    static func generateNestedStructs(
        root: String,
        allComponents: [String],
        structNames: [String],
        depth: Int,
        indent: String
    ) -> String {
        let name = structNames[depth]
        let prefixComponents = Array(allComponents[0...depth])
        let valueExpr = InductiveMacro.generate(root: root, components: prefixComponents)
        let inner = indent + "    "

        var lines = [
            "\(indent)public struct \(name): DependentTypes {",
            "\(inner)public static let value = \(valueExpr)",
        ]

        if depth < structNames.count - 1 {
            lines.append(generateNestedStructs(
                root: root,
                allComponents: allComponents,
                structNames: structNames,
                depth: depth + 1,
                indent: inner
            ))
        }

        lines.append("\(indent)}")
        return lines.joined(separator: "\n")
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
