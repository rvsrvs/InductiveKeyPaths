import InductiveKeyPathSyntax
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

// MARK: - InductiveAttachedDiagnostic

enum InductiveAttachedDiagnostic: DiagnosticMessage {
    case requiresRootKeyPathArgument
    case requiresExplicitRootType
    case mustBeAttachedToStruct
    case unsupportedComponent(String)
    case wrongNamesCount(expected: Int, got: Int)

    var message: String {
        switch self {
            case .requiresRootKeyPathArgument:
                #"@Inductive requires a keyPath: argument, e.g. @Inductive(keyPath: \Root.property)"#
            case .requiresExplicitRootType:
                #"@Inductive requires an explicit root type — use \Root.property or @Inductive<Root>(keyPath: \.property)"#
            case .mustBeAttachedToStruct:
                "@Inductive can only be applied to a struct"
            case let .unsupportedComponent(raw):
                "@Inductive does not support '\(raw)' — only stored-property access is supported in v1"
            case let .wrongNamesCount(expected, got):
                "@Inductive(keyPath:names:) requires exactly \(expected) name(s) — one per key path hop — but got \(got)"
        }
    }

    var diagnosticID: MessageID {
        switch self {
            case .requiresRootKeyPathArgument:
                MessageID(domain: "InductiveAttachedMacro", id: "requiresRootKeyPathArgument")
            case .requiresExplicitRootType:
                MessageID(domain: "InductiveAttachedMacro", id: "requiresExplicitRootType")
            case .mustBeAttachedToStruct:
                MessageID(domain: "InductiveAttachedMacro", id: "mustBeAttachedToStruct")
            case .unsupportedComponent:
                MessageID(domain: "InductiveAttachedMacro", id: "unsupportedComponent")
            case .wrongNamesCount:
                MessageID(domain: "InductiveAttachedMacro", id: "wrongNamesCount")
        }
    }

    var severity: DiagnosticSeverity {
        .error
    }
}

// MARK: - InductiveAttachedMacro

public struct InductiveAttachedMacro: ExtensionMacro, MemberMacro {
    // MARK: ExtensionMacro

    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo _: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        guard declaration.as(StructDeclSyntax.self) != nil else {
            context.diagnose(Diagnostic(node: node, message: InductiveAttachedDiagnostic.mustBeAttachedToStruct))
            return []
        }

        guard let args = node.arguments?.as(LabeledExprListSyntax.self) else {
            context.diagnose(Diagnostic(node: node, message: InductiveAttachedDiagnostic.requiresRootKeyPathArgument))
            return []
        }

        guard let kpArg = args.first(where: { $0.label?.text == "keyPath" }),
              let kpExpr = kpArg.expression.as(KeyPathExprSyntax.self) else
        {
            context.diagnose(Diagnostic(node: node, message: InductiveAttachedDiagnostic.requiresRootKeyPathArgument))
            return []
        }

        guard let rootType = Self.rootType(from: node, keyPath: kpExpr) else {
            context.diagnose(Diagnostic(node: node, message: InductiveAttachedDiagnostic.requiresExplicitRootType))
            return []
        }

        // Derive the first nested struct name so the extension can emit
        // `typealias Next = <FirstStruct>.Value`.
        let firstChildStructName: String? = if let namesArg = args.first(where: { $0.label?.text == "names" }),
                                               let arrayExpr = namesArg.expression.as(ArrayExprSyntax.self),
                                               let firstElem = arrayExpr.elements.first,
                                               let lit = firstElem.expression.as(StringLiteralExprSyntax.self),
                                               let seg = lit.segments.first?.as(StringSegmentSyntax.self)
        {
            seg.content.text
        } else {
            kpExpr.components
                .first?
                .component.as(KeyPathPropertyComponentSyntax.self)?
                .declName.baseName.text
                .upperCamelCased
        }

        return try [ExtensionDeclSyntax](
            dependentTypesConformance: kpExpr,
            rootType: rootType,
            rootAlias: "Root",
            firstChildStructName: firstChildStructName,
            providingExtensionsOf: type
        )
    }

    // MARK: MemberMacro

    public static func expansion(
        of node: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        conformingTo _: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        guard let args = node.arguments?.as(LabeledExprListSyntax.self),
              args.first(where: { $0.label?.text == "keyPath" }) != nil else
        {
            return []
        }

        // Non-struct and missing-root errors are diagnosed by ExtensionMacro (single source
        // of truth). MemberMacro silently returns [] for those cases to avoid duplicates.
        guard declaration.as(StructDeclSyntax.self) != nil else { return [] }

        guard let kpArg = args.first(where: { $0.label?.text == "keyPath" }),
              let kpExpr = kpArg.expression.as(KeyPathExprSyntax.self) else
        {
            return []
        }
        guard let rootType = Self.rootType(from: node, keyPath: kpExpr) else {
            return []
        }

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
            context.diagnose(Diagnostic(node: node, message: InductiveAttachedDiagnostic.requiresRootKeyPathArgument))
            return []
        }

        let structNames: [String]
        if let namesArg = args.first(where: { $0.label?.text == "names" }),
           let arrayExpr = namesArg.expression.as(ArrayExprSyntax.self)
        {
            let parsed = arrayExpr.elements.compactMap { el -> String? in
                guard let lit = el.expression.as(StringLiteralExprSyntax.self),
                      let seg = lit.segments.first?.as(StringSegmentSyntax.self) else { return nil }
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

        let aliasDecl = DeclSyntax(TypeAliasDeclSyntax(publicTypeAlias: "Root", to: rootType))
        // Use the outer struct name (e.g. "CompanyToHub") as parentNavStructName so that
        // depth-0 generates \CompanyToHub.Value.division (routes through the nav struct's
        // Value alias) rather than \Company.division (uses the model type name directly).
        let outerStructName = declaration.as(StructDeclSyntax.self)?.name.text ?? rootType
        let structDecl = try DeclSyntax(StructDeclSyntax(
            inductiveNode: structNames,
            depth: 0,
            root: rootType,
            allComponents: components,
            parentNavStructName: outerStructName,
            accumulatedStepExprs: []
        ))
        return [aliasDecl, structDecl]
    }
}

// MARK: - Root type extraction

extension InductiveAttachedMacro {
    /// Returns the root type name from either the key path's explicit root
    /// (`\Root.foo`) or the attribute's first generic argument (`@Inductive<Root>`).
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

// MARK: - [ExtensionDeclSyntax] builder

extension [ExtensionDeclSyntax] {
    /// Builds the extension that conforms the attached struct to
    /// `DependentTypes, InductiveTypes, OpticPathTypes, LensTypes`.
    ///
    /// The outer struct is the root node of the hierarchy: `value = \Root.self` (identity path)
    /// and a `keyPath` member with the full plain KeyPath for direct traversal.
    init(
        dependentTypesConformance kpExpr: KeyPathExprSyntax,
        rootType _: String,
        rootAlias: String,
        firstChildStructName: String? = nil,
        providingExtensionsOf type: some TypeSyntaxProtocol
    ) throws {
        let compParts = kpExpr.components.compactMap { comp -> String? in
            comp.component.as(KeyPathPropertyComponentSyntax.self)?.declName.baseName.text
        }
        let nextTypeName = firstChildStructName.map { "\($0).Value" } ?? "Never"

        let nonisolatedModifier = DeclModifierSyntax(
            name: .keyword(.nonisolated),
            detail: DeclModifierDetailSyntax(
                leftParen: .leftParenToken(),
                detail: .keyword(.unsafe),
                rightParen: .rightParenToken(trailingTrivia: .space)
            )
        )

        let keyPathType = TypeSyntax(IdentifierTypeSyntax(
            name: .identifier("KeyPath"),
            genericArgumentClause: GenericArgumentClauseSyntax(
                arguments: GenericArgumentListSyntax([
                    GenericArgumentSyntax(
                        argument: .type(TypeSyntax(IdentifierTypeSyntax(name: .identifier("Predecessor")))),
                        trailingComma: .commaToken(trailingTrivia: .space)
                    ),
                    GenericArgumentSyntax(
                        argument: .type(TypeSyntax(IdentifierTypeSyntax(name: .identifier("Value"))))
                    ),
                ])
            )
        ))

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
                        value: ExprSyntax(identityKeyPath: rootAlias)
                    )
                ),
            ])
        )

        let stepDecl = VariableDeclSyntax(
            modifiers: DeclModifierListSyntax([
                nonisolatedModifier,
                DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space)),
                DeclModifierSyntax(name: .keyword(.static, trailingTrivia: .space)),
            ]),
            bindingSpecifier: .keyword(.let, trailingTrivia: .space),
            bindings: PatternBindingListSyntax([
                PatternBindingSyntax(
                    pattern: IdentifierPatternSyntax(identifier: .identifier("step")),
                    typeAnnotation: TypeAnnotationSyntax(
                        colon: .colonToken(trailingTrivia: .space),
                        type: keyPathType
                    ),
                    initializer: InitializerClauseSyntax(
                        equal: .equalToken(leadingTrivia: .space, trailingTrivia: .space),
                        value: ExprSyntax(identityKeyPath: rootAlias)
                    )
                ),
            ])
        )

        let componentsDecl = VariableDeclSyntax(
            modifiers: DeclModifierListSyntax([
                nonisolatedModifier,
                DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space)),
                DeclModifierSyntax(name: .keyword(.static, trailingTrivia: .space)),
            ]),
            bindingSpecifier: .keyword(.let, trailingTrivia: .space),
            bindings: PatternBindingListSyntax([
                PatternBindingSyntax(
                    pattern: IdentifierPatternSyntax(identifier: .identifier("components")),
                    typeAnnotation: TypeAnnotationSyntax(
                        colon: .colonToken(trailingTrivia: .space),
                        type: TypeSyntax(ArrayTypeSyntax(
                            element: TypeSyntax(IdentifierTypeSyntax(name: .identifier("AnyKeyPath")))
                        ))
                    ),
                    initializer: InitializerClauseSyntax(
                        equal: .equalToken(leadingTrivia: .space, trailingTrivia: .space),
                        value: ExprSyntax(ArrayExprSyntax(elements: ArrayElementListSyntax([])))
                    )
                ),
            ])
        )

        var memberItems: [MemberBlockItemSyntax] = [
            MemberBlockItemSyntax(decl: DeclSyntax(valueDecl)),
        ]
        if !compParts.isEmpty {
            let keyPathDecl = VariableDeclSyntax(
                modifiers: DeclModifierListSyntax([
                    DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space)),
                    DeclModifierSyntax(name: .keyword(.static, trailingTrivia: .space)),
                ]),
                bindingSpecifier: .keyword(.let, trailingTrivia: .space),
                bindings: PatternBindingListSyntax([
                    PatternBindingSyntax(
                        pattern: IdentifierPatternSyntax(identifier: .identifier("keyPath")),
                        initializer: InitializerClauseSyntax(
                            equal: .equalToken(leadingTrivia: .space, trailingTrivia: .space),
                            value: ExprSyntax(absoluteKeyPath: rootAlias, components: compParts)
                        )
                    ),
                ])
            )
            memberItems.append(MemberBlockItemSyntax(decl: DeclSyntax(keyPathDecl)))
        }
        memberItems += [
            MemberBlockItemSyntax(decl: DeclSyntax(TypeAliasDeclSyntax(publicTypeAlias: "Predecessor", to: rootAlias))),
            MemberBlockItemSyntax(decl: DeclSyntax(TypeAliasDeclSyntax(publicTypeAlias: "Next", to: nextTypeName))),
            MemberBlockItemSyntax(decl: DeclSyntax(TypeAliasDeclSyntax(publicTypeAlias: "Value", to: "D.Value"))),
            MemberBlockItemSyntax(decl: DeclSyntax(stepDecl)),
            MemberBlockItemSyntax(decl: DeclSyntax(componentsDecl)),
        ]

        let conformances = ["DependentTypes", "InductiveTypes", "OpticPathTypes", "LensTypes"]
        let inheritedTypes = InheritedTypeListSyntax(conformances.enumerated().map { i, typeName in
            InheritedTypeSyntax(
                type: TypeSyntax(IdentifierTypeSyntax(name: .identifier(typeName))),
                trailingComma: i < conformances.count - 1 ? .commaToken(trailingTrivia: .space) : nil
            )
        })

        self = [
            ExtensionDeclSyntax(
                extensionKeyword: .keyword(.extension, trailingTrivia: .space),
                extendedType: TypeSyntax(type.trimmed),
                inheritanceClause: InheritanceClauseSyntax(
                    colon: .colonToken(trailingTrivia: .space),
                    inheritedTypes: inheritedTypes
                ),
                memberBlock: MemberBlockSyntax(members: MemberBlockItemListSyntax(memberItems))
            ),
        ]
    }
}
