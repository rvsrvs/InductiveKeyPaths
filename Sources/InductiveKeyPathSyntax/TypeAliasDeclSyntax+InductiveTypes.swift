import SwiftSyntax

public extension TypeAliasDeclSyntax {
    /// `public typealias Name = TypeName`
    init(publicTypeAlias name: String, to typeName: String) {
        self.init(
            modifiers: DeclModifierListSyntax([
                DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space)),
            ]),
            name: .identifier(name),
            initializer: TypeInitializerClauseSyntax(
                equal: .equalToken(leadingTrivia: .space, trailingTrivia: .space),
                value: TypeSyntax(dottedName: typeName)
            )
        )
    }
}
