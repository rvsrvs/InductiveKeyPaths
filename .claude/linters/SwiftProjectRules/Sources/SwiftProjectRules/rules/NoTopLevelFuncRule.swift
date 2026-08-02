import SwiftSyntax

struct NoTopLevelFuncRule: LintRule {
    func violations(in tree: SourceFileSyntax, file: String, converter: SourceLocationConverter) -> [Violation] {
        let visitor = NoTopLevelFuncVisitor(file: file, converter: converter)
        visitor.walk(tree)
        return visitor.violations
    }
}

private final class NoTopLevelFuncVisitor: BaseVisitor {
    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
        if isAtFileScope(node) {
            addViolation(
                at: node.name,
                ruleID: "no-top-level-func",
                fix: "Move '\(node.name.text)' to an init on its return type or a static computed property"
            )
        }
        return .visitChildren
    }

    private func isAtFileScope(_ node: FunctionDeclSyntax) -> Bool {
        var current = node.parent
        while let c = current {
            if c.is(StructDeclSyntax.self) || c.is(ClassDeclSyntax.self) ||
                c.is(EnumDeclSyntax.self) || c.is(ExtensionDeclSyntax.self) ||
                c.is(ActorDeclSyntax.self) || c.is(ProtocolDeclSyntax.self)
            {
                return false
            }
            if c.is(FunctionDeclSyntax.self) || c.is(InitializerDeclSyntax.self) ||
                c.is(ClosureExprSyntax.self)
            {
                return false
            }
            current = c.parent
        }
        return true
    }
}
