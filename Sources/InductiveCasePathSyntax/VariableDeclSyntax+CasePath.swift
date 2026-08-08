import InductiveKeyPathSyntax
import SwiftSyntax
import SwiftSyntaxBuilder

public extension VariableDeclSyntax {
    /// Builds `public var caseName: CasePathAccessor<TypeName, ValueType> { CasePathAccessor(embed:extract:) }`.
    // swiftlint:disable:next function_body_length
    init(casePathProperty info: CaseInfo, typeName: String) throws {
        let valueTypeSyntax: TypeSyntax = "\(raw: info.valueType)"
        let casePathType = TypeSyntax(IdentifierTypeSyntax(
            name: .identifier("CasePathAccessor"),
            genericArgumentClause: GenericArgumentClauseSyntax(arguments: GenericArgumentListSyntax([
                GenericArgumentSyntax(
                    argument: .type(TypeSyntax(IdentifierTypeSyntax(name: .identifier(typeName)))),
                    trailingComma: .commaToken(trailingTrivia: .space)
                ),
                GenericArgumentSyntax(argument: .type(valueTypeSyntax)),
            ]))
        ))
        let anyCasePathCall = FunctionCallExprSyntax(
            calledExpression: ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier("CasePathAccessor"))),
            leftParen: .leftParenToken(),
            arguments: LabeledExprListSyntax([
                LabeledExprSyntax(
                    label: .identifier("embed"),
                    colon: .colonToken(trailingTrivia: .space),
                    expression: ExprSyntax(ClosureExprSyntax(embedding: info)),
                    trailingComma: .commaToken(trailingTrivia: .space)
                ),
                LabeledExprSyntax(
                    label: .identifier("extract"),
                    colon: .colonToken(trailingTrivia: .space),
                    expression: ExprSyntax(ClosureExprSyntax(extracting: info))
                ),
            ]),
            rightParen: .rightParenToken()
        )
        self.init(
            modifiers: DeclModifierListSyntax([
                DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space)),
            ]),
            bindingSpecifier: .keyword(.var, trailingTrivia: .space),
            bindings: PatternBindingListSyntax([
                PatternBindingSyntax(
                    pattern: IdentifierPatternSyntax(identifier: .identifier(info.name)),
                    typeAnnotation: TypeAnnotationSyntax(
                        colon: .colonToken(trailingTrivia: .space),
                        type: casePathType
                    ),
                    accessorBlock: AccessorBlockSyntax(
                        leftBrace: .leftBraceToken(leadingTrivia: .space),
                        accessors: .getter(CodeBlockItemListSyntax([
                            CodeBlockItemSyntax(item: .expr(ExprSyntax(anyCasePathCall))),
                        ])),
                        rightBrace: .rightBraceToken()
                    )
                ),
            ])
        )
    }
}

// MARK: - Private embed/extract closure builders

private extension ClosureExprSyntax {
    // swiftlint:disable:next function_body_length
    init(embedding info: CaseInfo) {
        switch info.paramCount {
            case 0:
                // { _ in .caseName }
                self = ClosureExprSyntax(
                    signature: ClosureSignatureSyntax(
                        parameterClause: .simpleInput(ClosureShorthandParameterListSyntax([
                            ClosureShorthandParameterSyntax(name: .wildcardToken()),
                        ])),
                        inKeyword: .keyword(.in)
                    ),
                    statements: CodeBlockItemListSyntax([
                        CodeBlockItemSyntax(item: .expr(ExprSyntax(MemberAccessExprSyntax(
                            period: .periodToken(),
                            declName: DeclReferenceExprSyntax(baseName: .identifier(info.name))
                        )))),
                    ])
                )
            case 1:
                // { .caseName($0) }
                self = ClosureExprSyntax(statements: CodeBlockItemListSyntax([
                    CodeBlockItemSyntax(item: .expr(ExprSyntax(FunctionCallExprSyntax(
                        calledExpression: ExprSyntax(MemberAccessExprSyntax(
                            period: .periodToken(),
                            declName: DeclReferenceExprSyntax(baseName: .identifier(info.name))
                        )),
                        leftParen: .leftParenToken(),
                        arguments: LabeledExprListSyntax([
                            LabeledExprSyntax(expression: ExprSyntax(
                                DeclReferenceExprSyntax(baseName: .dollarIdentifier("$0"))
                            )),
                        ]),
                        rightParen: .rightParenToken()
                    )))),
                ]))
            default:
                // { .caseName($0.0, $0.1, ...) }
                let tupleArgs = LabeledExprListSyntax((0 ..< info.paramCount).map { i in
                    LabeledExprSyntax(
                        expression: ExprSyntax(MemberAccessExprSyntax(
                            base: ExprSyntax(DeclReferenceExprSyntax(baseName: .dollarIdentifier("$0"))),
                            period: .periodToken(),
                            declName: DeclReferenceExprSyntax(baseName: .integerLiteral("\(i)"))
                        )),
                        trailingComma: i < info.paramCount - 1 ? .commaToken(trailingTrivia: .space) : nil
                    )
                })
                self = ClosureExprSyntax(statements: CodeBlockItemListSyntax([
                    CodeBlockItemSyntax(item: .expr(ExprSyntax(FunctionCallExprSyntax(
                        calledExpression: ExprSyntax(MemberAccessExprSyntax(
                            period: .periodToken(),
                            declName: DeclReferenceExprSyntax(baseName: .identifier(info.name))
                        )),
                        leftParen: .leftParenToken(),
                        arguments: tupleArgs,
                        rightParen: .rightParenToken()
                    )))),
                ]))
        }
    }

    // swiftlint:disable:next function_body_length
    init(extracting info: CaseInfo) {
        let returnNil = CodeBlockItemSyntax(item: .stmt(StmtSyntax(
            ReturnStmtSyntax(expression: ExprSyntax(NilLiteralExprSyntax()))
        )))

        switch info.paramCount {
            case 0:
                // { if case .caseName = $0 { return () } return nil }
                let condition = MatchingPatternConditionSyntax(
                    caseKeyword: .keyword(.case),
                    pattern: PatternSyntax(ExpressionPatternSyntax(expression: ExprSyntax(
                        MemberAccessExprSyntax(
                            period: .periodToken(),
                            declName: DeclReferenceExprSyntax(baseName: .identifier(info.name))
                        )
                    ))),
                    initializer: InitializerClauseSyntax(
                        equal: .equalToken(leadingTrivia: .space, trailingTrivia: .space),
                        value: ExprSyntax(DeclReferenceExprSyntax(baseName: .dollarIdentifier("$0")))
                    )
                )
                let ifExpr = IfExprSyntax(
                    conditions: ConditionElementListSyntax([
                        ConditionElementSyntax(condition: .matchingPattern(condition)),
                    ]),
                    body: CodeBlockSyntax(statements: CodeBlockItemListSyntax([
                        CodeBlockItemSyntax(item: .stmt(StmtSyntax(ReturnStmtSyntax(
                            expression: ExprSyntax(TupleExprSyntax(elements: LabeledExprListSyntax([])))
                        )))),
                    ]))
                )
                self = ClosureExprSyntax(statements: CodeBlockItemListSyntax([
                    CodeBlockItemSyntax(item: .expr(ExprSyntax(ifExpr))),
                    returnNil,
                ]))
            case 1:
                // { if case let .caseName(v) = $0 { return v } return nil }
                let letPattern = ValueBindingPatternSyntax(
                    bindingSpecifier: .keyword(.let),
                    pattern: PatternSyntax(ExpressionPatternSyntax(expression: ExprSyntax(
                        FunctionCallExprSyntax(
                            calledExpression: ExprSyntax(MemberAccessExprSyntax(
                                period: .periodToken(),
                                declName: DeclReferenceExprSyntax(baseName: .identifier(info.name))
                            )),
                            leftParen: .leftParenToken(),
                            arguments: LabeledExprListSyntax([
                                LabeledExprSyntax(expression: ExprSyntax(
                                    DeclReferenceExprSyntax(baseName: .identifier("v"))
                                )),
                            ]),
                            rightParen: .rightParenToken()
                        )
                    )))
                )
                let condition = MatchingPatternConditionSyntax(
                    caseKeyword: .keyword(.case),
                    pattern: PatternSyntax(letPattern),
                    initializer: InitializerClauseSyntax(
                        equal: .equalToken(leadingTrivia: .space, trailingTrivia: .space),
                        value: ExprSyntax(DeclReferenceExprSyntax(baseName: .dollarIdentifier("$0")))
                    )
                )
                let ifExpr = IfExprSyntax(
                    conditions: ConditionElementListSyntax([
                        ConditionElementSyntax(condition: .matchingPattern(condition)),
                    ]),
                    body: CodeBlockSyntax(statements: CodeBlockItemListSyntax([
                        CodeBlockItemSyntax(item: .stmt(StmtSyntax(ReturnStmtSyntax(
                            expression: ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier("v")))
                        )))),
                    ]))
                )
                self = ClosureExprSyntax(statements: CodeBlockItemListSyntax([
                    CodeBlockItemSyntax(item: .expr(ExprSyntax(ifExpr))),
                    returnNil,
                ]))
            default:
                // { if case let .caseName(a, b) = $0 { return (a, b) } return nil }
                let bindVarNames = (0 ..< info.paramCount).map { String.tupleVar(at: $0) }
                let letPattern = ValueBindingPatternSyntax(
                    bindingSpecifier: .keyword(.let),
                    pattern: PatternSyntax(ExpressionPatternSyntax(expression: ExprSyntax(
                        FunctionCallExprSyntax(
                            calledExpression: ExprSyntax(MemberAccessExprSyntax(
                                period: .periodToken(),
                                declName: DeclReferenceExprSyntax(baseName: .identifier(info.name))
                            )),
                            leftParen: .leftParenToken(),
                            arguments: LabeledExprListSyntax(bindVarNames.enumerated().map { i, name in
                                LabeledExprSyntax(
                                    expression: ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier(name))),
                                    trailingComma: i < bindVarNames.count - 1 ? .commaToken(trailingTrivia: .space) : nil
                                )
                            }),
                            rightParen: .rightParenToken()
                        )
                    )))
                )
                let condition = MatchingPatternConditionSyntax(
                    caseKeyword: .keyword(.case),
                    pattern: PatternSyntax(letPattern),
                    initializer: InitializerClauseSyntax(
                        equal: .equalToken(leadingTrivia: .space, trailingTrivia: .space),
                        value: ExprSyntax(DeclReferenceExprSyntax(baseName: .dollarIdentifier("$0")))
                    )
                )
                let tupleReturn = TupleExprSyntax(elements: LabeledExprListSyntax(
                    bindVarNames.enumerated().map { i, name in
                        LabeledExprSyntax(
                            expression: ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier(name))),
                            trailingComma: i < bindVarNames.count - 1 ? .commaToken(trailingTrivia: .space) : nil
                        )
                    }
                ))
                let ifExpr = IfExprSyntax(
                    conditions: ConditionElementListSyntax([
                        ConditionElementSyntax(condition: .matchingPattern(condition)),
                    ]),
                    body: CodeBlockSyntax(statements: CodeBlockItemListSyntax([
                        CodeBlockItemSyntax(item: .stmt(StmtSyntax(ReturnStmtSyntax(
                            expression: ExprSyntax(tupleReturn)
                        )))),
                    ]))
                )
                self = ClosureExprSyntax(statements: CodeBlockItemListSyntax([
                    CodeBlockItemSyntax(item: .expr(ExprSyntax(ifExpr))),
                    returnNil,
                ]))
        }
    }
}
