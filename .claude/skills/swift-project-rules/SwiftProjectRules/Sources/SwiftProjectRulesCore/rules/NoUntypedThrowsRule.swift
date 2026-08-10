import SwiftSyntax

public struct NoUntypedThrowsRule: LintRule {
    public init() {}
    public func violations(in tree: SourceFileSyntax, file: String, converter: SourceLocationConverter) -> [Violation] {
        let visitor = NoUntypedThrowsVisitor(file: file, converter: converter)
        visitor.walk(tree)
        return visitor.violations
    }
}

private final class NoUntypedThrowsVisitor: BaseVisitor {
    override func visit(_ node: ThrowsClauseSyntax) -> SyntaxVisitorContinueKind {
        // "rethrows" is allowed; only bare "throws" without an error type is a violation
        guard node.throwsSpecifier.text == "throws" else { return .visitChildren }
        if node.type == nil {
            addViolation(
                at: node,
                ruleID: "no-untyped-throws",
                fix: "Use typed throws: throws(ErrorType) or return Result<T, ErrorType>"
            )
        }
        return .visitChildren
    }
}
