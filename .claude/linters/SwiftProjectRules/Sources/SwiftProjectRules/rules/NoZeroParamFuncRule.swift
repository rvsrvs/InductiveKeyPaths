import SwiftSyntax

struct NoZeroParamFuncRule: LintRule {
    func violations(in tree: SourceFileSyntax, file: String, converter: SourceLocationConverter) -> [Violation] {
        let visitor = NoZeroParamFuncVisitor(file: file, converter: converter)
        visitor.walk(tree)
        return visitor.violations
    }
}

private final class NoZeroParamFuncVisitor: BaseVisitor {
    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
        // Skip operator declarations
        switch node.name.tokenKind {
            case .binaryOperator, .prefixOperator, .postfixOperator:
                return .visitChildren
            default:
                break
        }

        let params = node.signature.parameterClause.parameters
        guard params.isEmpty else { return .visitChildren }

        // Static vs. instance distinction for the fix message
        let isStatic = node.modifiers.contains { $0.name.text == "static" || $0.name.text == "class" }

        // Skip the @main entry point — Swift requires `static func main()` exactly.
        // Instance methods named "main" in arbitrary types are still flagged.
        if node.name.text == "main" && isStatic {
            return .visitChildren
        }
        let name = node.name.text
        let fix = isStatic
            ? "Replace static func \(name)() with 'static var \(name): ReturnType'"
            : "Replace func \(name)() with 'var \(name): ReturnType'"

        addViolation(at: node.name, ruleID: "no-zero-param-func", fix: fix)
        return .visitChildren
    }
}
