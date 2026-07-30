import InductiveCasePathSyntax
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

// MARK: - PrismCasePathAttachedDiagnostic

enum PrismCasePathAttachedDiagnostic: DiagnosticMessage {
    case requiresCasePathArgument
    case requiresExplicitRootType
    case mustBeAttachedToStruct
    case unsupportedComponent(String)

    var message: String {
        switch self {
            case .requiresCasePathArgument:
                #"@Prism(casePath:) requires a casePath: argument, e.g. @Prism(casePath: \OrgUnit.Cases.division)"#
            case .requiresExplicitRootType:
                #"@Prism(casePath:) requires an explicit root type in the key path"#
            case .mustBeAttachedToStruct:
                "@Prism(casePath:) can only be applied to a struct"
            case let .unsupportedComponent(raw):
                "@Prism(casePath:) does not support '\(raw)' — only case access is supported"
        }
    }

    var diagnosticID: MessageID {
        switch self {
            case .requiresCasePathArgument:
                MessageID(domain: "PrismCasePathAttachedMacro", id: "requiresCasePathArgument")
            case .requiresExplicitRootType:
                MessageID(domain: "PrismCasePathAttachedMacro", id: "requiresExplicitRootType")
            case .mustBeAttachedToStruct:
                MessageID(domain: "PrismCasePathAttachedMacro", id: "mustBeAttachedToStruct")
            case .unsupportedComponent:
                MessageID(domain: "PrismCasePathAttachedMacro", id: "unsupportedComponent")
        }
    }

    var severity: DiagnosticSeverity {
        .error
    }
}

// MARK: - PrismCasePathAttachedMacro

public struct PrismCasePathAttachedMacro: ExtensionMacro, MemberMacro {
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
            context.diagnose(Diagnostic(node: node, message: PrismCasePathAttachedDiagnostic.mustBeAttachedToStruct))
            return []
        }

        guard let args = node.arguments?.as(LabeledExprListSyntax.self) else {
            context.diagnose(Diagnostic(node: node, message: PrismCasePathAttachedDiagnostic.requiresCasePathArgument))
            return []
        }

        guard let cpArg = args.first(where: { $0.label?.text == "casePath" }),
              let kpExpr = cpArg.expression.as(KeyPathExprSyntax.self) else
        {
            context.diagnose(Diagnostic(node: node, message: PrismCasePathAttachedDiagnostic.requiresCasePathArgument))
            return []
        }

        guard let rootType = kpExpr.root?.trimmedDescription else {
            context.diagnose(Diagnostic(node: node, message: PrismCasePathAttachedDiagnostic.requiresExplicitRootType))
            return []
        }

        // Collect all property components, skipping the leading "Cases" accessor.
        var allComponents: [String] = []
        for comp in kpExpr.components {
            guard let prop = comp.component.as(KeyPathPropertyComponentSyntax.self) else {
                context.diagnose(Diagnostic(
                    node: Syntax(comp),
                    message: PrismCasePathAttachedDiagnostic.unsupportedComponent(comp.component.trimmedDescription)
                ))
                return []
            }
            allComponents.append(prop.declName.baseName.text)
        }

        // Drop the first component ("Cases") — it is the @CasePathable accessor, not a case name.
        let components = Array(allComponents.dropFirst())
        guard !components.isEmpty else {
            context.diagnose(Diagnostic(node: node, message: PrismCasePathAttachedDiagnostic.requiresCasePathArgument))
            return []
        }

        // @Prism(casePath:) only supports a single-hop case path, e.g. \Root.Cases.caseName.
        // The anchor key path is \Root.Cases.caseName.
        let gadtExpr = ExprSyntax(inductiveCasePathStruct: rootType, caseName: components[0])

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

        return [
            ExtensionDeclSyntax(
                extensionKeyword: .keyword(.extension, trailingTrivia: .space),
                extendedType: TypeSyntax(type.trimmed),
                inheritanceClause: InheritanceClauseSyntax(
                    colon: .colonToken(trailingTrivia: .space),
                    inheritedTypes: inheritedTypes
                ),
                memberBlock: MemberBlockSyntax(members: MemberBlockItemListSyntax([
                    MemberBlockItemSyntax(decl: DeclSyntax(valueDecl)),
                ]))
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
