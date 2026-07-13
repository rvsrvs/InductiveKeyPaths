import SwiftSyntax

public extension VariableDeclSyntax {
    /// Builds `[access] [static] let name = InductiveKeyPath(...)`.
    init(inductiveDecl name: String, root: String, components: [String], access: String, isStatic: Bool) {
        var mods: [DeclModifierSyntax] = []
        if !access.isEmpty, access != "internal" {
            mods.append(DeclModifierSyntax(name: .identifier(access, trailingTrivia: .spaces(1))))
        }
        if isStatic {
            mods.append(DeclModifierSyntax(name: .keyword(.static, trailingTrivia: .spaces(1))))
        }
        self.init(
            modifiers: DeclModifierListSyntax(mods),
            bindingSpecifier: .keyword(.let, trailingTrivia: .spaces(1)),
            bindings: PatternBindingListSyntax([
                PatternBindingSyntax(
                    pattern: IdentifierPatternSyntax(identifier: .identifier(name)),
                    initializer: InitializerClauseSyntax(
                        equal: .equalToken(leadingTrivia: .spaces(1), trailingTrivia: .spaces(1)),
                        value: ExprSyntax(inductiveKeyPath: root, components: components)
                    )
                ),
            ])
        )
    }
}
