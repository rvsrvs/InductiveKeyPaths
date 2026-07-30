import SwiftSyntax
import SwiftSyntaxBuilder

public extension ExtensionDeclSyntax {
    /// Builds `extension TypeName: CasePathable { public struct AllCasePaths { ... } ... }`.
    // swiftlint:disable:next function_body_length
    init(casePathable cases: [CaseInfo], conformingTo type: some TypeSyntaxProtocol) throws {
        let allCasePathsMembers = try cases.map { c in
            try MemberBlockItemSyntax(decl: DeclSyntax(VariableDeclSyntax(
                casePathProperty: c,
                typeName: TypeSyntax(type).trimmedDescription
            )))
        }
        let allCasePathsStruct = StructDeclSyntax(
            modifiers: DeclModifierListSyntax([
                DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space)),
            ]),
            name: .identifier("AllCasePaths"),
            memberBlock: MemberBlockSyntax(members: MemberBlockItemListSyntax(allCasePathsMembers))
        )
        let allCasePathsDecl = VariableDeclSyntax(
            modifiers: DeclModifierListSyntax([
                DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space)),
                DeclModifierSyntax(name: .keyword(.static, trailingTrivia: .space)),
            ]),
            bindingSpecifier: .keyword(.var, trailingTrivia: .space),
            bindings: PatternBindingListSyntax([
                PatternBindingSyntax(
                    pattern: IdentifierPatternSyntax(identifier: .identifier("allCasePaths")),
                    typeAnnotation: TypeAnnotationSyntax(
                        colon: .colonToken(trailingTrivia: .space),
                        type: TypeSyntax(IdentifierTypeSyntax(name: .identifier("AllCasePaths")))
                    ),
                    accessorBlock: AccessorBlockSyntax(
                        leftBrace: .leftBraceToken(leadingTrivia: .space),
                        accessors: .getter(CodeBlockItemListSyntax([
                            CodeBlockItemSyntax(item: .expr(ExprSyntax(FunctionCallExprSyntax(
                                calledExpression: ExprSyntax(MemberAccessExprSyntax(
                                    period: .periodToken(),
                                    declName: DeclReferenceExprSyntax(baseName: .keyword(.`init`))
                                )),
                                leftParen: .leftParenToken(),
                                arguments: LabeledExprListSyntax([]),
                                rightParen: .rightParenToken()
                            )))),
                        ])),
                        rightBrace: .rightBraceToken()
                    )
                ),
            ])
        )
        self.init(
            extensionKeyword: .keyword(.extension, trailingTrivia: .space),
            extendedType: TypeSyntax(type.trimmed),
            inheritanceClause: InheritanceClauseSyntax(
                colon: .colonToken(trailingTrivia: .space),
                inheritedTypes: InheritedTypeListSyntax([
                    InheritedTypeSyntax(type: TypeSyntax(IdentifierTypeSyntax(
                        name: .identifier("CasePathable")
                    ))),
                ])
            ),
            memberBlock: MemberBlockSyntax(members: MemberBlockItemListSyntax([
                MemberBlockItemSyntax(decl: DeclSyntax(allCasePathsStruct)),
                MemberBlockItemSyntax(decl: DeclSyntax(allCasePathsDecl)),
            ]))
        )
    }
}
