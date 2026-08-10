import SwiftSyntax

public struct NoRuntimeReflectionRule: LintRule {
    public init() {}
    public func violations(in tree: SourceFileSyntax, file: String, converter: SourceLocationConverter) -> [Violation] {
        let visitor = NoRuntimeReflectionVisitor(file: file, converter: converter)
        visitor.walk(tree)
        return visitor.violations
    }
}

private final class NoRuntimeReflectionVisitor: BaseVisitor {
    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        if let ref = node.calledExpression.as(DeclReferenceExprSyntax.self) {
            switch ref.baseName.text {
                case "Mirror":
                    addViolation(
                        at: node,
                        ruleID: "no-runtime-reflection",
                        fix: "Replace Mirror with compile-time generics or static dispatch"
                    )
                case "type":
                    // type(of: x) — confirm by checking the argument label
                    if node.arguments.first?.label?.text == "of" {
                        addViolation(
                            at: node,
                            ruleID: "no-runtime-reflection",
                            fix: "Replace type(of:) with a generic type parameter or associated type"
                        )
                    }
                default:
                    break
            }
        }
        return .visitChildren
    }
}
