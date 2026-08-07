import InductiveKeyPathSyntax
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

// MARK: - LensAttachedDiagnostic

enum LensAttachedDiagnostic: DiagnosticMessage {
    case requiresRootKeyPathArgument
    case requiresExplicitRootType
    case mustBeAttachedToStruct
    case unsupportedComponent(String)
    case readOnlyMustBeLiteral

    var message: String {
        switch self {
            case .requiresRootKeyPathArgument:
                #"@Lens requires a keyPath: argument, e.g. @Lens(keyPath: \Root.property)"#
            case .requiresExplicitRootType:
                #"@Lens requires an explicit root type — use \Root.property or @Lens<Root>(keyPath: \.property)"#
            case .mustBeAttachedToStruct:
                "@Lens can only be applied to a struct"
            case let .unsupportedComponent(raw):
                "@Lens does not support '\(raw)' — only stored-property access is supported in v1"
            case .readOnlyMustBeLiteral:
                "@Lens readOnly: must be a boolean literal (true or false)"
        }
    }

    var diagnosticID: MessageID {
        switch self {
            case .requiresRootKeyPathArgument:
                MessageID(domain: "LensAttachedMacro", id: "requiresRootKeyPathArgument")
            case .requiresExplicitRootType:
                MessageID(domain: "LensAttachedMacro", id: "requiresExplicitRootType")
            case .mustBeAttachedToStruct:
                MessageID(domain: "LensAttachedMacro", id: "mustBeAttachedToStruct")
            case .unsupportedComponent:
                MessageID(domain: "LensAttachedMacro", id: "unsupportedComponent")
            case .readOnlyMustBeLiteral:
                MessageID(domain: "LensAttachedMacro", id: "readOnlyMustBeLiteral")
        }
    }

    var severity: DiagnosticSeverity {
        .error
    }
}

// MARK: - LensAttachedMacro

public struct LensAttachedMacro: ExtensionMacro, MemberMacro {
    // MARK: ExtensionMacro

    // swiftlint:disable:next function_body_length
    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo _: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        guard declaration.as(StructDeclSyntax.self) != nil else {
            context.diagnose(Diagnostic(node: node, message: LensAttachedDiagnostic.mustBeAttachedToStruct))
            return []
        }

        guard let args = node.arguments?.as(LabeledExprListSyntax.self) else {
            context.diagnose(Diagnostic(node: node, message: LensAttachedDiagnostic.requiresRootKeyPathArgument))
            return []
        }

        guard let kpArg = args.first(where: { $0.label?.text == "keyPath" }),
              let kpExpr = kpArg.expression.as(KeyPathExprSyntax.self) else
        {
            context.diagnose(Diagnostic(node: node, message: LensAttachedDiagnostic.requiresRootKeyPathArgument))
            return []
        }

        guard let rootType = Self.rootType(from: node, keyPath: kpExpr) else {
            context.diagnose(Diagnostic(node: node, message: LensAttachedDiagnostic.requiresExplicitRootType))
            return []
        }

        var components: [String] = []
        for comp in kpExpr.components {
            guard let prop = comp.component.as(KeyPathPropertyComponentSyntax.self) else {
                context.diagnose(Diagnostic(
                    node: Syntax(comp),
                    message: LensAttachedDiagnostic.unsupportedComponent(comp.component.trimmedDescription)
                ))
                return []
            }
            components.append(prop.declName.baseName.text)
        }
        guard !components.isEmpty else {
            context.diagnose(Diagnostic(node: node, message: LensAttachedDiagnostic.requiresRootKeyPathArgument))
            return []
        }

        // @Lens is writable-by-default (a lens); `readOnly: true` opts back to the read-only
        // InductiveKeyPath getter family (D1). `readOnly:` must be a boolean literal — the macro
        // cannot evaluate a runtime expression.
        let namespace: String
        if let readOnlyArg = args.first(where: { $0.label?.text == "readOnly" }) {
            guard let literal = readOnlyArg.expression.as(BooleanLiteralExprSyntax.self) else {
                context.diagnose(Diagnostic(
                    node: Syntax(readOnlyArg.expression),
                    message: LensAttachedDiagnostic.readOnlyMustBeLiteral
                ))
                return []
            }
            namespace = literal.literal.tokenKind == .keyword(.true) ? "InductiveKeyPath" : "InductiveWritableKeyPath"
        } else {
            namespace = "InductiveWritableKeyPath"
        }

        let gadtExpr = ExprSyntax(inductiveKeyPath: rootType, components: components, namespace: namespace)

        let valueDecl = VariableDeclSyntax(
            modifiers: DeclModifierListSyntax([
                DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space)),
                DeclModifierSyntax(name: .keyword(.static, trailingTrivia: .space)),
            ]),
            bindingSpecifier: .keyword(.let, trailingTrivia: .space),
            bindings: PatternBindingListSyntax([
                PatternBindingSyntax(
                    pattern: IdentifierPatternSyntax(identifier: .identifier("value")),
                    initializer: InitializerClauseSyntax(
                        equal: .equalToken(leadingTrivia: .space, trailingTrivia: .space),
                        value: gadtExpr
                    )
                ),
            ])
        )

        let inheritedTypes = InheritedTypeListSyntax([
            InheritedTypeSyntax(
                type: TypeSyntax(IdentifierTypeSyntax(name: .identifier("DependentTypes")))
            ),
        ])

        // Build one `public enum XxxHop {}` declaration per hop in this key path.
        let hopTypeNames = ExprSyntax.hopTypeNames(root: rootType, components: components)
        let hopDecls: [MemberBlockItemSyntax] = hopTypeNames.map { hopName in
            MemberBlockItemSyntax(decl: DeclSyntax(EnumDeclSyntax(
                modifiers: DeclModifierListSyntax([
                    DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space)),
                ]),
                name: .identifier(hopName),
                memberBlock: MemberBlockSyntax(members: MemberBlockItemListSyntax([]))
            )))
        }
        let allMembers = MemberBlockItemListSyntax(hopDecls + [MemberBlockItemSyntax(decl: DeclSyntax(valueDecl))])

        return [
            ExtensionDeclSyntax(
                extensionKeyword: .keyword(.extension, trailingTrivia: .space),
                extendedType: TypeSyntax(type.trimmed),
                inheritanceClause: InheritanceClauseSyntax(
                    colon: .colonToken(trailingTrivia: .space),
                    inheritedTypes: inheritedTypes
                ),
                memberBlock: MemberBlockSyntax(members: allMembers)
            ),
        ]
    }

    // MARK: MemberMacro

    public static func expansion(
        of _: AttributeSyntax,
        providingMembersOf _: some DeclGroupSyntax,
        conformingTo _: [TypeSyntax],
        in _: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        []
    }
}

// MARK: - Root type extraction

extension LensAttachedMacro {
    /// Returns the root type name from either the key path's explicit root
    /// (`\Root.foo`) or the attribute's first generic argument (`@Lens<Root>`).
    static func rootType(from node: AttributeSyntax, keyPath kpExpr: KeyPathExprSyntax) -> String? {
        if let root = kpExpr.root {
            return root.trimmedDescription
        }
        if let identType = node.attributeName.as(IdentifierTypeSyntax.self),
           let genericArgs = identType.genericArgumentClause,
           let firstArg = genericArgs.arguments.first
        {
            return firstArg.argument.trimmedDescription
        }
        return nil
    }
}
