import SwiftSyntax

public extension StructDeclSyntax {
    /// Recursively builds the nested struct at `depth`, along with all descendants.
    ///
    /// Mirrors `InductiveAttachedMacro.generateNestedStructs(...)` exactly;
    /// the generated source must be identical.
    init(
        inductiveNode structNames: [String],
        depth: Int,
        root: String,
        allComponents: [String],
        parentNavStructName: String,
        accumulatedStepExprs: [ExprSyntax]
    ) throws {
        let name = structNames[depth]
        let isLeaf = depth == structNames.count - 1

        let predecessorType: String
        let stepExpr: ExprSyntax
        if depth == 0 {
            predecessorType = root
            stepExpr = ExprSyntax(absoluteKeyPath: root, component: allComponents[0])
        } else {
            predecessorType = "\(parentNavStructName).Value"
            stepExpr = ExprSyntax(absoluteKeyPath: "\(parentNavStructName).Value", component: allComponents[depth])
        }

        let thisAccumulated = accumulatedStepExprs + [stepExpr]
        let nextType = isLeaf ? "Never" : "\(structNames[depth + 1]).D.Value"
        let rootAlias = "\(parentNavStructName).Root"
        let valueComponents = Array(allComponents[0 ... depth])

        // Build members
        let nonisolatedModifier = DeclModifierSyntax(
            name: .keyword(.nonisolated),
            detail: DeclModifierDetailSyntax(
                leftParen: .leftParenToken(),
                detail: .keyword(.unsafe),
                rightParen: .rightParenToken(trailingTrivia: .space)
            )
        )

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
                        value: ExprSyntax(absoluteKeyPath: "Root", components: valueComponents)
                    )
                ),
            ])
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
                        value: stepExpr
                    )
                ),
            ])
        )

        let componentsArrayType = TypeSyntax(ArrayTypeSyntax(
            element: TypeSyntax(IdentifierTypeSyntax(name: .identifier("String")))
        ))

        let componentsElements = ArrayElementListSyntax(
            valueComponents.map { componentName in
                ArrayElementSyntax(
                    expression: ExprSyntax(StringLiteralExprSyntax(
                        openingQuote: .stringQuoteToken(),
                        segments: StringLiteralSegmentListSyntax([
                            .stringSegment(StringSegmentSyntax(content: .stringSegment(componentName))),
                        ]),
                        closingQuote: .stringQuoteToken()
                    )),
                    trailingComma: .commaToken(trailingTrivia: .space)
                )
            }
        )

        let componentsDecl = VariableDeclSyntax(
            modifiers: DeclModifierListSyntax([
                DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space)),
                DeclModifierSyntax(name: .keyword(.static, trailingTrivia: .space)),
            ]),
            bindingSpecifier: .keyword(.let, trailingTrivia: .space),
            bindings: PatternBindingListSyntax([
                PatternBindingSyntax(
                    pattern: IdentifierPatternSyntax(identifier: .identifier("components")),
                    typeAnnotation: TypeAnnotationSyntax(
                        colon: .colonToken(trailingTrivia: .space),
                        type: componentsArrayType
                    ),
                    initializer: InitializerClauseSyntax(
                        equal: .equalToken(leadingTrivia: .space, trailingTrivia: .space),
                        value: ExprSyntax(ArrayExprSyntax(elements: componentsElements))
                    )
                ),
            ])
        )

        var memberItems: [MemberBlockItemSyntax] = [
            MemberBlockItemSyntax(decl: DeclSyntax(TypeAliasDeclSyntax(publicTypeAlias: "Root", to: rootAlias))),
            MemberBlockItemSyntax(
                decl: DeclSyntax(TypeAliasDeclSyntax(publicTypeAlias: "Predecessor", to: predecessorType))
            ),
            MemberBlockItemSyntax(decl: DeclSyntax(TypeAliasDeclSyntax(publicTypeAlias: "Value", to: "D.Value"))),
            MemberBlockItemSyntax(decl: DeclSyntax(TypeAliasDeclSyntax(publicTypeAlias: "Next", to: nextType))),
            MemberBlockItemSyntax(decl: DeclSyntax(valueDecl)),
            MemberBlockItemSyntax(decl: DeclSyntax(stepDecl)),
            MemberBlockItemSyntax(decl: DeclSyntax(componentsDecl)),
        ]

        if !isLeaf {
            let childStruct = try StructDeclSyntax(
                inductiveNode: structNames,
                depth: depth + 1,
                root: root,
                allComponents: allComponents,
                parentNavStructName: name,
                accumulatedStepExprs: thisAccumulated
            )
            memberItems.append(MemberBlockItemSyntax(decl: DeclSyntax(childStruct)))
        }

        let conformances = ["DependentTypes", "InductiveTypes", "OpticPathTypes", "LensTypes"]
        let inheritedTypes = InheritedTypeListSyntax(conformances.enumerated().map { i, typeName in
            InheritedTypeSyntax(
                type: TypeSyntax(IdentifierTypeSyntax(name: .identifier(typeName))),
                trailingComma: i < conformances.count - 1 ? .commaToken(trailingTrivia: .space) : nil
            )
        })

        self.init(
            modifiers: DeclModifierListSyntax([
                DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space)),
            ]),
            name: .identifier(name),
            inheritanceClause: InheritanceClauseSyntax(
                colon: .colonToken(trailingTrivia: .space),
                inheritedTypes: inheritedTypes
            ),
            memberBlock: MemberBlockSyntax(members: MemberBlockItemListSyntax(memberItems))
        )
    }
}
