import InductiveKeyPathSyntax
import SwiftSyntax
import SwiftSyntaxBuilder

// MARK: - PrismExtract witness builder

public extension EnumDeclSyntax {
    /// Builds the `_{CaseName}Prism: PrismExtract` nested witness type for a single case.
    ///
    /// Generated output example for `case timeout(_ v: Duration)` on `NetworkError`:
    ///
    /// ```swift
    /// public enum _TimeoutPrism: PrismExtract {
    ///     public typealias Root = NetworkError
    ///     public typealias Value = Duration
    ///     public static func _prismExtract(from root: borrowing NetworkError) -> Duration? {
    ///         guard case .timeout(let v) = root else { return nil }
    ///         return v
    ///     }
    ///     public static func _prismEmbed(_ value: consuming Duration) -> NetworkError {
    ///         .timeout(value)
    ///     }
    /// }
    /// ```
    // swiftlint:disable:next function_body_length
    init(prismExtractWitness c: CaseInfo, typeName: String) {
        let witnessName = "_\(c.name.upperCamelCased)Prism"
        let extractBody = c.prismExtractBody
        let embedBody = c.prismEmbedBody

        let members: [MemberBlockItemSyntax] = [
            MemberBlockItemSyntax(decl: DeclSyntax(
                TypeAliasDeclSyntax(
                    modifiers: DeclModifierListSyntax([
                        DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space)),
                    ]),
                    typealiasKeyword: .keyword(.typealias, trailingTrivia: .space),
                    name: .identifier("Root"),
                    initializer: TypeInitializerClauseSyntax(
                        equal: .equalToken(leadingTrivia: .space, trailingTrivia: .space),
                        value: TypeSyntax(IdentifierTypeSyntax(name: .identifier(typeName)))
                    )
                )
            )),
            MemberBlockItemSyntax(decl: DeclSyntax(
                TypeAliasDeclSyntax(
                    modifiers: DeclModifierListSyntax([
                        DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space)),
                    ]),
                    typealiasKeyword: .keyword(.typealias, trailingTrivia: .space),
                    name: .identifier("Value"),
                    initializer: TypeInitializerClauseSyntax(
                        equal: .equalToken(leadingTrivia: .space, trailingTrivia: .space),
                        value: TypeSyntax(IdentifierTypeSyntax(name: .identifier(c.valueType)))
                    )
                )
            )),
            MemberBlockItemSyntax(decl: DeclSyntax(FunctionDeclSyntax(
                modifiers: DeclModifierListSyntax([
                    DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space)),
                    DeclModifierSyntax(name: .keyword(.static, trailingTrivia: .space)),
                ]),
                funcKeyword: .keyword(.func, trailingTrivia: .space),
                name: .identifier("_prismExtract"),
                signature: FunctionSignatureSyntax(
                    parameterClause: FunctionParameterClauseSyntax(
                        parameters: FunctionParameterListSyntax([
                            FunctionParameterSyntax(
                                firstName: .identifier("from"),
                                secondName: .identifier("root"),
                                colon: .colonToken(trailingTrivia: .space),
                                type: AttributedTypeSyntax(
                                    specifiers: TypeSpecifierListSyntax([
                                        .simpleTypeSpecifier(SimpleTypeSpecifierSyntax(
                                            specifier: .keyword(.borrowing, trailingTrivia: .space)
                                        )),
                                    ]),
                                    baseType: TypeSyntax(IdentifierTypeSyntax(name: .identifier(typeName)))
                                )
                            ),
                        ])
                    ),
                    returnClause: ReturnClauseSyntax(
                        arrow: .arrowToken(leadingTrivia: .space, trailingTrivia: .space),
                        type: OptionalTypeSyntax(
                            wrappedType: TypeSyntax(IdentifierTypeSyntax(name: .identifier(c.valueType)))
                        )
                    )
                ),
                body: CodeBlockSyntax(statements: CodeBlockItemListSyntax(extractBody))
            ))),
            MemberBlockItemSyntax(decl: DeclSyntax(FunctionDeclSyntax(
                modifiers: DeclModifierListSyntax([
                    DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space)),
                    DeclModifierSyntax(name: .keyword(.static, trailingTrivia: .space)),
                ]),
                funcKeyword: .keyword(.func, trailingTrivia: .space),
                name: .identifier("_prismEmbed"),
                signature: FunctionSignatureSyntax(
                    parameterClause: FunctionParameterClauseSyntax(
                        parameters: FunctionParameterListSyntax([
                            FunctionParameterSyntax(
                                firstName: .wildcardToken(trailingTrivia: .space),
                                secondName: .identifier("value"),
                                colon: .colonToken(trailingTrivia: .space),
                                type: AttributedTypeSyntax(
                                    specifiers: TypeSpecifierListSyntax([
                                        .simpleTypeSpecifier(SimpleTypeSpecifierSyntax(
                                            specifier: .keyword(.consuming, trailingTrivia: .space)
                                        )),
                                    ]),
                                    baseType: TypeSyntax(IdentifierTypeSyntax(name: .identifier(c.valueType)))
                                )
                            ),
                        ])
                    ),
                    returnClause: ReturnClauseSyntax(
                        arrow: .arrowToken(leadingTrivia: .space, trailingTrivia: .space),
                        type: TypeSyntax(IdentifierTypeSyntax(name: .identifier(typeName)))
                    )
                ),
                body: CodeBlockSyntax(statements: CodeBlockItemListSyntax(embedBody))
            ))),
        ]

        self.init(
            modifiers: DeclModifierListSyntax([
                DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space)),
            ]),
            name: .identifier(witnessName),
            inheritanceClause: InheritanceClauseSyntax(
                colon: .colonToken(trailingTrivia: .space),
                inheritedTypes: InheritedTypeListSyntax([
                    InheritedTypeSyntax(
                        type: TypeSyntax(IdentifierTypeSyntax(name: .identifier("PrismExtract")))
                    ),
                ])
            ),
            memberBlock: MemberBlockSyntax(members: MemberBlockItemListSyntax(members))
        )
    }
}

// MARK: - Private body builders (CaseInfo extension)

private extension CaseInfo {
    /// Builds the `_prismExtract` function body for this case's shape.
    ///
    /// The RHS of the `guard case` uses `copy root` — required because `root` is a `borrowing`
    /// parameter and pattern matching against an enum consumes the value when the
    /// Lifetimes experimental feature is enabled. Explicit `copy` produces a stack copy of
    /// the borrowed enum before the case dispatch, preserving the zero-heap invariant for
    /// `Copyable` enums.
    var prismExtractBody: [CodeBlockItemSyntax] {
        // `copy root` — the RHS of the guard case pattern match.
        // Required: with Lifetimes experimental feature, a `borrowing` parameter cannot be
        // consumed by pattern matching; `copy root` explicitly copies it first.
        let copyRootExpr = ExprSyntax(CopyExprSyntax(
            copyKeyword: .keyword(.copy, trailingTrivia: .space),
            expression: ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier("root")))
        ))

        switch paramCount {
            case 0:
                // guard case .caseName = copy root else { return nil }
                // return ()
                return [
                    CodeBlockItemSyntax(item: .stmt(StmtSyntax(
                        GuardStmtSyntax(
                            guardKeyword: .keyword(.guard, trailingTrivia: .space),
                            conditions: ConditionElementListSyntax([
                                ConditionElementSyntax(condition: .matchingPattern(
                                    MatchingPatternConditionSyntax(
                                        caseKeyword: .keyword(.case, trailingTrivia: .space),
                                        pattern: PatternSyntax(ExpressionPatternSyntax(
                                            expression: ExprSyntax(MemberAccessExprSyntax(
                                                period: .periodToken(),
                                                declName: DeclReferenceExprSyntax(
                                                    baseName: .identifier(name)
                                                )
                                            ))
                                        )),
                                        initializer: InitializerClauseSyntax(
                                            equal: .equalToken(leadingTrivia: .space, trailingTrivia: .space),
                                            value: copyRootExpr
                                        )
                                    )
                                )),
                            ]),
                            elseKeyword: .keyword(.else, leadingTrivia: .space, trailingTrivia: .space),
                            body: CodeBlockSyntax(statements: CodeBlockItemListSyntax([
                                CodeBlockItemSyntax(item: .stmt(StmtSyntax(
                                    ReturnStmtSyntax(expression: ExprSyntax(NilLiteralExprSyntax()))
                                ))),
                            ]))
                        )
                    ))),
                    CodeBlockItemSyntax(item: .stmt(StmtSyntax(
                        ReturnStmtSyntax(
                            returnKeyword: .keyword(.return, trailingTrivia: .space),
                            expression: ExprSyntax(TupleExprSyntax(elements: LabeledExprListSyntax([])))
                        )
                    ))),
                ]
            case 1:
                // guard case .caseName(let v) = copy root else { return nil }
                // return v
                return [
                    CodeBlockItemSyntax(item: .stmt(StmtSyntax(
                        GuardStmtSyntax(
                            guardKeyword: .keyword(.guard, trailingTrivia: .space),
                            conditions: ConditionElementListSyntax([
                                ConditionElementSyntax(condition: .matchingPattern(
                                    MatchingPatternConditionSyntax(
                                        caseKeyword: .keyword(.case, trailingTrivia: .space),
                                        pattern: PatternSyntax(ExpressionPatternSyntax(
                                            expression: ExprSyntax(FunctionCallExprSyntax(
                                                calledExpression: ExprSyntax(MemberAccessExprSyntax(
                                                    period: .periodToken(),
                                                    declName: DeclReferenceExprSyntax(baseName: .identifier(name))
                                                )),
                                                leftParen: .leftParenToken(),
                                                arguments: LabeledExprListSyntax([
                                                    LabeledExprSyntax(expression: ExprSyntax(
                                                        PatternExprSyntax(pattern: PatternSyntax(
                                                            ValueBindingPatternSyntax(
                                                                bindingSpecifier: .keyword(.let, trailingTrivia: .space),
                                                                pattern: PatternSyntax(
                                                                    IdentifierPatternSyntax(identifier: .identifier("v"))
                                                                )
                                                            )
                                                        ))
                                                    )),
                                                ]),
                                                rightParen: .rightParenToken()
                                            ))
                                        )),
                                        initializer: InitializerClauseSyntax(
                                            equal: .equalToken(leadingTrivia: .space, trailingTrivia: .space),
                                            value: copyRootExpr
                                        )
                                    )
                                )),
                            ]),
                            elseKeyword: .keyword(.else, leadingTrivia: .space, trailingTrivia: .space),
                            body: CodeBlockSyntax(statements: CodeBlockItemListSyntax([
                                CodeBlockItemSyntax(item: .stmt(StmtSyntax(
                                    ReturnStmtSyntax(expression: ExprSyntax(NilLiteralExprSyntax()))
                                ))),
                            ]))
                        )
                    ))),
                    CodeBlockItemSyntax(item: .stmt(StmtSyntax(
                        ReturnStmtSyntax(
                            returnKeyword: .keyword(.return, trailingTrivia: .space),
                            expression: ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier("v")))
                        )
                    ))),
                ]
            default:
                // guard case .caseName(let a, let b) = copy root else { return nil }
                // return (a, b)
                let bindVarNames = (0 ..< paramCount).map { String.tupleVar(at: $0) }
                let letBindings = LabeledExprListSyntax(bindVarNames.enumerated().map { i, varName in
                    LabeledExprSyntax(
                        expression: ExprSyntax(PatternExprSyntax(pattern: PatternSyntax(
                            ValueBindingPatternSyntax(
                                bindingSpecifier: .keyword(.let, trailingTrivia: .space),
                                pattern: PatternSyntax(IdentifierPatternSyntax(identifier: .identifier(varName)))
                            )
                        ))),
                        trailingComma: i < bindVarNames.count - 1 ? .commaToken(trailingTrivia: .space) : nil
                    )
                })
                let tupleReturnElems = LabeledExprListSyntax(bindVarNames.enumerated().map { i, varName in
                    LabeledExprSyntax(
                        expression: ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier(varName))),
                        trailingComma: i < bindVarNames.count - 1 ? .commaToken(trailingTrivia: .space) : nil
                    )
                })
                return [
                    CodeBlockItemSyntax(item: .stmt(StmtSyntax(
                        GuardStmtSyntax(
                            guardKeyword: .keyword(.guard, trailingTrivia: .space),
                            conditions: ConditionElementListSyntax([
                                ConditionElementSyntax(condition: .matchingPattern(
                                    MatchingPatternConditionSyntax(
                                        caseKeyword: .keyword(.case, trailingTrivia: .space),
                                        pattern: PatternSyntax(ExpressionPatternSyntax(
                                            expression: ExprSyntax(FunctionCallExprSyntax(
                                                calledExpression: ExprSyntax(MemberAccessExprSyntax(
                                                    period: .periodToken(),
                                                    declName: DeclReferenceExprSyntax(baseName: .identifier(name))
                                                )),
                                                leftParen: .leftParenToken(),
                                                arguments: letBindings,
                                                rightParen: .rightParenToken()
                                            ))
                                        )),
                                        initializer: InitializerClauseSyntax(
                                            equal: .equalToken(leadingTrivia: .space, trailingTrivia: .space),
                                            value: copyRootExpr
                                        )
                                    )
                                )),
                            ]),
                            elseKeyword: .keyword(.else, leadingTrivia: .space, trailingTrivia: .space),
                            body: CodeBlockSyntax(statements: CodeBlockItemListSyntax([
                                CodeBlockItemSyntax(item: .stmt(StmtSyntax(
                                    ReturnStmtSyntax(expression: ExprSyntax(NilLiteralExprSyntax()))
                                ))),
                            ]))
                        )
                    ))),
                    CodeBlockItemSyntax(item: .stmt(StmtSyntax(
                        ReturnStmtSyntax(
                            returnKeyword: .keyword(.return, trailingTrivia: .space),
                            expression: ExprSyntax(TupleExprSyntax(elements: tupleReturnElems))
                        )
                    ))),
                ]
        }
    }

    /// Builds the `_prismEmbed` function body for this case's shape.
    var prismEmbedBody: [CodeBlockItemSyntax] {
        let embedExpr: ExprSyntax
        switch paramCount {
            case 0:
                // .caseName
                embedExpr = ExprSyntax(MemberAccessExprSyntax(
                    period: .periodToken(),
                    declName: DeclReferenceExprSyntax(baseName: .identifier(name))
                ))
            case 1:
                // .caseName(value)
                embedExpr = ExprSyntax(FunctionCallExprSyntax(
                    calledExpression: ExprSyntax(MemberAccessExprSyntax(
                        period: .periodToken(),
                        declName: DeclReferenceExprSyntax(baseName: .identifier(name))
                    )),
                    leftParen: .leftParenToken(),
                    arguments: LabeledExprListSyntax([
                        LabeledExprSyntax(expression: ExprSyntax(
                            DeclReferenceExprSyntax(baseName: .identifier("value"))
                        )),
                    ]),
                    rightParen: .rightParenToken()
                ))
            default:
                // .caseName(value.0, value.1, ...)
                let tupleArgs = LabeledExprListSyntax((0 ..< paramCount).map { i in
                    LabeledExprSyntax(
                        expression: ExprSyntax(MemberAccessExprSyntax(
                            base: ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier("value"))),
                            period: .periodToken(),
                            declName: DeclReferenceExprSyntax(baseName: .integerLiteral("\(i)"))
                        )),
                        trailingComma: i < paramCount - 1 ? .commaToken(trailingTrivia: .space) : nil
                    )
                })
                embedExpr = ExprSyntax(FunctionCallExprSyntax(
                    calledExpression: ExprSyntax(MemberAccessExprSyntax(
                        period: .periodToken(),
                        declName: DeclReferenceExprSyntax(baseName: .identifier(name))
                    )),
                    leftParen: .leftParenToken(),
                    arguments: tupleArgs,
                    rightParen: .rightParenToken()
                ))
        }
        return [
            CodeBlockItemSyntax(item: .stmt(StmtSyntax(
                ReturnStmtSyntax(
                    returnKeyword: .keyword(.return, trailingTrivia: .space),
                    expression: embedExpr
                )
            ))),
        ]
    }
}
