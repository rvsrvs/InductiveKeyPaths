import SwiftSyntax

public struct NoExistentialAnyRule: LintRule {
    public init() {}
    public func violations(in tree: SourceFileSyntax, file: String, converter: SourceLocationConverter) -> [Violation] {
        let visitor = NoExistentialAnyVisitor(file: file, converter: converter)
        visitor.walk(tree)
        return visitor.violations
    }
}

private final class NoExistentialAnyVisitor: BaseVisitor {
    override func visit(_ node: SomeOrAnyTypeSyntax) -> SyntaxVisitorContinueKind {
        if node.someOrAnySpecifier.text == "any" {
            addViolation(
                at: node,
                ruleID: "no-existential-any",
                fix: "Replace 'any \(node.constraint.trimmedDescription)' with a generic parameter or 'some \(node.constraint.trimmedDescription)'"
            )
        }
        return .visitChildren
    }
}
