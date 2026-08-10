import SwiftSyntax

public struct NoBareAnyRule: LintRule {
    public init() {}
    public func violations(in tree: SourceFileSyntax, file: String, converter: SourceLocationConverter) -> [Violation] {
        let visitor = NoBareAnyVisitor(file: file, converter: converter)
        visitor.walk(tree)
        return visitor.violations
    }
}

private final class NoBareAnyVisitor: BaseVisitor {
    override func visit(_ node: IdentifierTypeSyntax) -> SyntaxVisitorContinueKind {
        let name = node.name.text
        // AnyObject is a legitimate constraint keyword (e.g. `T: AnyObject`) — only flag bare `Any`
        if name == "Any" {
            addViolation(
                at: node,
                ruleID: "no-bare-any",
                fix: "Replace Any with a generic type parameter <T> or constrained type"
            )
        }
        return .visitChildren
    }
}
