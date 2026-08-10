import SwiftSyntax

public struct NoEscapingRule: LintRule {
    public init() {}
    public func violations(in tree: SourceFileSyntax, file: String, converter: SourceLocationConverter) -> [Violation] {
        let visitor = NoEscapingVisitor(file: file, converter: converter)
        visitor.walk(tree)
        return visitor.violations
    }
}

private final class NoEscapingVisitor: BaseVisitor {
    override func visit(_ node: AttributeSyntax) -> SyntaxVisitorContinueKind {
        if node.attributeName.trimmedDescription == "escaping" {
            addViolation(
                at: node,
                ruleID: "no-escaping",
                fix: "Replace @escaping closure with async/await or borrowing ownership"
            )
        }
        return .skipChildren
    }
}
