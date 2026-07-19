import InductiveKeyPathSyntax
import SwiftSyntax
import SwiftSyntaxBuilder

public extension EnumDeclSyntax {
    /// Builds `public enum Prisms { ... }` with static InductiveCasePath leaves and PrismTypes node structs.
    init(prisms cases: [CaseInfo], for typeName: String) throws {
        let layer2: [MemberBlockItemSyntax] = cases.map { c in
            // Build InductiveCasePath.Leaf<TypeName, ValueType> as a member type
            let leafMemberType = TypeSyntax(MemberTypeSyntax(
                baseType: TypeSyntax(IdentifierTypeSyntax(name: .identifier("InductiveCasePath"))),
                period: .periodToken(),
                name: .identifier("Leaf"),
                genericArgumentClause: GenericArgumentClauseSyntax(arguments: GenericArgumentListSyntax([
                    GenericArgumentSyntax(
                        argument: .type(TypeSyntax(IdentifierTypeSyntax(name: .identifier(typeName)))),
                        trailingComma: .commaToken(trailingTrivia: .space)
                    ),
                    GenericArgumentSyntax(argument: .type(TypeSyntax("\(raw: c.valueType)"))),
                ]))
            ))
            let caseKeyPath = ExprSyntax(KeyPathExprSyntax(
                root: TypeSyntax(dottedName: typeName),
                components: KeyPathComponentListSyntax([
                    KeyPathComponentSyntax(
                        period: .periodToken(),
                        component: .property(KeyPathPropertyComponentSyntax(
                            declName: DeclReferenceExprSyntax(baseName: .identifier("Cases"))
                        ))
                    ),
                    KeyPathComponentSyntax(
                        period: .periodToken(),
                        component: .property(KeyPathPropertyComponentSyntax(
                            declName: DeclReferenceExprSyntax(baseName: .identifier(c.name))
                        ))
                    ),
                ])
            ))
            let nameExpr = ExprSyntax(StringLiteralExprSyntax(
                openingQuote: .stringQuoteToken(),
                segments: StringLiteralSegmentListSyntax([
                    .stringSegment(StringSegmentSyntax(content: .stringSegment(c.name))),
                ]),
                closingQuote: .stringQuoteToken()
            ))
            let leafCall = FunctionCallExprSyntax(
                calledExpression: ExprSyntax(MemberAccessExprSyntax(
                    base: ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier("InductiveCasePath"))),
                    period: .periodToken(),
                    name: .identifier("Leaf")
                )),
                leftParen: .leftParenToken(),
                arguments: LabeledExprListSyntax([
                    LabeledExprSyntax(
                        label: .identifier("casePath"),
                        colon: .colonToken(trailingTrivia: .space),
                        expression: caseKeyPath,
                        trailingComma: .commaToken(trailingTrivia: .space)
                    ),
                    LabeledExprSyntax(
                        label: .identifier("name"),
                        colon: .colonToken(trailingTrivia: .space),
                        expression: nameExpr
                    ),
                ]),
                rightParen: .rightParenToken()
            )
            let staticLet = VariableDeclSyntax(
                modifiers: DeclModifierListSyntax([
                    DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space)),
                    DeclModifierSyntax(name: .keyword(.static, trailingTrivia: .space)),
                ]),
                bindingSpecifier: .keyword(.let, trailingTrivia: .space),
                bindings: PatternBindingListSyntax([
                    PatternBindingSyntax(
                        pattern: IdentifierPatternSyntax(identifier: .identifier(c.name)),
                        typeAnnotation: TypeAnnotationSyntax(
                            colon: .colonToken(trailingTrivia: .space),
                            type: leafMemberType
                        ),
                        initializer: InitializerClauseSyntax(
                            equal: .equalToken(leadingTrivia: .space, trailingTrivia: .space),
                            value: ExprSyntax(leafCall)
                        )
                    ),
                ])
            )
            return MemberBlockItemSyntax(decl: DeclSyntax(staticLet))
        }

        let layer3: [MemberBlockItemSyntax] = cases.map { c in
            MemberBlockItemSyntax(decl: DeclSyntax(StructDeclSyntax(prismNode: c, typeName: typeName)))
        }

        self.init(
            modifiers: DeclModifierListSyntax([
                DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space)),
            ]),
            name: .identifier("Prisms"),
            memberBlock: MemberBlockSyntax(members: MemberBlockItemListSyntax(layer2 + layer3))
        )
    }
}

// MARK: - Private node struct builder

private extension StructDeclSyntax {
    init(prismNode c: CaseInfo, typeName: String) {
        let valueTypeSyntax: TypeSyntax = "\(raw: c.valueType)"

        let casePathType = TypeSyntax(IdentifierTypeSyntax(
            name: .identifier("CasePath"),
            genericArgumentClause: GenericArgumentClauseSyntax(arguments: GenericArgumentListSyntax([
                GenericArgumentSyntax(
                    argument: .type(TypeSyntax(IdentifierTypeSyntax(name: .identifier(typeName)))),
                    trailingComma: .commaToken(trailingTrivia: .space)
                ),
                GenericArgumentSyntax(argument: .type(valueTypeSyntax)),
            ]))
        ))
        let caseKeyPathExpr = KeyPathExprSyntax(
            root: TypeSyntax(dottedName: typeName),
            components: KeyPathComponentListSyntax([
                KeyPathComponentSyntax(
                    period: .periodToken(),
                    component: .property(KeyPathPropertyComponentSyntax(
                        declName: DeclReferenceExprSyntax(baseName: .identifier("Cases"))
                    ))
                ),
                KeyPathComponentSyntax(
                    period: .periodToken(),
                    component: .property(KeyPathPropertyComponentSyntax(
                        declName: DeclReferenceExprSyntax(baseName: .identifier(c.name))
                    ))
                ),
            ])
        )
        let publicMod = DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space))
        let rootAlias = TypeAliasDeclSyntax(
            modifiers: DeclModifierListSyntax([publicMod]),
            name: .identifier("Root"),
            initializer: TypeInitializerClauseSyntax(
                equal: .equalToken(leadingTrivia: .space, trailingTrivia: .space),
                value: TypeSyntax(IdentifierTypeSyntax(name: .identifier(typeName)))
            )
        )
        let predecessorAlias = TypeAliasDeclSyntax(
            modifiers: DeclModifierListSyntax([publicMod]),
            name: .identifier("Predecessor"),
            initializer: TypeInitializerClauseSyntax(
                equal: .equalToken(leadingTrivia: .space, trailingTrivia: .space),
                value: TypeSyntax(IdentifierTypeSyntax(name: .identifier(typeName)))
            )
        )
        let valueAlias = TypeAliasDeclSyntax(
            modifiers: DeclModifierListSyntax([publicMod]),
            name: .identifier("Value"),
            initializer: TypeInitializerClauseSyntax(
                equal: .equalToken(leadingTrivia: .space, trailingTrivia: .space),
                value: valueTypeSyntax
            )
        )
        let caseStepDecl = VariableDeclSyntax(
            modifiers: DeclModifierListSyntax([
                publicMod,
                DeclModifierSyntax(name: .keyword(.static, trailingTrivia: .space)),
            ]),
            bindingSpecifier: .keyword(.var, trailingTrivia: .space),
            bindings: PatternBindingListSyntax([
                PatternBindingSyntax(
                    pattern: IdentifierPatternSyntax(identifier: .identifier("caseStep")),
                    typeAnnotation: TypeAnnotationSyntax(
                        colon: .colonToken(trailingTrivia: .space),
                        type: casePathType
                    ),
                    accessorBlock: AccessorBlockSyntax(
                        leftBrace: .leftBraceToken(leadingTrivia: .space),
                        accessors: .getter(CodeBlockItemListSyntax([
                            CodeBlockItemSyntax(item: .expr(ExprSyntax(caseKeyPathExpr))),
                        ])),
                        rightBrace: .rightBraceToken()
                    )
                ),
            ])
        )
        let componentsDecl = VariableDeclSyntax(
            modifiers: DeclModifierListSyntax([
                publicMod,
                DeclModifierSyntax(name: .keyword(.static, trailingTrivia: .space)),
            ]),
            bindingSpecifier: .keyword(.var, trailingTrivia: .space),
            bindings: PatternBindingListSyntax([
                PatternBindingSyntax(
                    pattern: IdentifierPatternSyntax(identifier: .identifier("components")),
                    typeAnnotation: TypeAnnotationSyntax(
                        colon: .colonToken(trailingTrivia: .space),
                        type: TypeSyntax(ArrayTypeSyntax(
                            element: TypeSyntax(IdentifierTypeSyntax(name: .identifier("String")))
                        ))
                    ),
                    accessorBlock: AccessorBlockSyntax(
                        leftBrace: .leftBraceToken(leadingTrivia: .space),
                        accessors: .getter(CodeBlockItemListSyntax([
                            CodeBlockItemSyntax(item: .expr(ExprSyntax(ArrayExprSyntax(
                                elements: ArrayElementListSyntax([
                                    ArrayElementSyntax(expression: ExprSyntax(StringLiteralExprSyntax(
                                        openingQuote: .stringQuoteToken(),
                                        segments: StringLiteralSegmentListSyntax([
                                            .stringSegment(StringSegmentSyntax(content: .stringSegment(c.name))),
                                        ]),
                                        closingQuote: .stringQuoteToken()
                                    ))),
                                ])
                            )))),
                        ])),
                        rightBrace: .rightBraceToken()
                    )
                ),
            ])
        )

        self = StructDeclSyntax(
            modifiers: DeclModifierListSyntax([
                DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space)),
            ]),
            name: .identifier(c.name.upperCamelCased + "Node"),
            inheritanceClause: InheritanceClauseSyntax(
                colon: .colonToken(trailingTrivia: .space),
                inheritedTypes: InheritedTypeListSyntax([
                    InheritedTypeSyntax(type: TypeSyntax(IdentifierTypeSyntax(name: .identifier("PrismTypes")))),
                ])
            ),
            memberBlock: MemberBlockSyntax(members: MemberBlockItemListSyntax([
                MemberBlockItemSyntax(decl: DeclSyntax(rootAlias)),
                MemberBlockItemSyntax(decl: DeclSyntax(predecessorAlias)),
                MemberBlockItemSyntax(decl: DeclSyntax(valueAlias)),
                MemberBlockItemSyntax(decl: DeclSyntax(caseStepDecl)),
                MemberBlockItemSyntax(decl: DeclSyntax(componentsDecl)),
            ]))
        )
    }
}
