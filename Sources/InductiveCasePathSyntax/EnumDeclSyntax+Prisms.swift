import InductiveKeyPathSyntax
import SwiftSyntax
import SwiftSyntaxBuilder

// MARK: - Path struct builder

public extension StructDeclSyntax {
    /// Generates:
    /// ```swift
    /// public struct {CaseName}Path: DependentTypes {
    ///     public static let value = InductiveCasePath.Leaf(
    ///         casePath: \TypeName.Cases.caseName,
    ///         name: "caseName"
    ///     )
    /// }
    /// ```
    init(casePathStruct c: CaseInfo, typeName: String) {
        let valueDecl = VariableDeclSyntax(
            publicStaticValue: ExprSyntax(inductiveCasePathStruct: typeName, caseName: c.name)
        )
        self.init(
            modifiers: DeclModifierListSyntax([
                DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space)),
            ]),
            name: .identifier(c.name.upperCamelCased + "Path"),
            inheritanceClause: InheritanceClauseSyntax(
                colon: .colonToken(trailingTrivia: .space),
                inheritedTypes: InheritedTypeListSyntax([
                    InheritedTypeSyntax(
                        type: TypeSyntax(IdentifierTypeSyntax(name: .identifier("DependentTypes")))
                    ),
                ])
            ),
            memberBlock: MemberBlockSyntax(members: MemberBlockItemListSyntax([
                MemberBlockItemSyntax(decl: DeclSyntax(valueDecl)),
            ]))
        )
    }
}

private extension VariableDeclSyntax {
    init(publicStaticValue value: ExprSyntax) {
        self.init(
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
                        value: value
                    )
                ),
            ])
        )
    }
}
