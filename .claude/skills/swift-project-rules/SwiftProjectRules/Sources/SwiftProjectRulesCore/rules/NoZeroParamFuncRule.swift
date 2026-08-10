import SwiftSyntax

public struct NoZeroParamFuncRule: LintRule {
    public init() {}
    public func violations(in tree: SourceFileSyntax, file: String, converter: SourceLocationConverter) -> [Violation] {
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

        // Skip @Test-annotated functions — Swift Testing requires zero-param func; a computed
        // property cannot carry @Test and would be rejected by the framework at compile time.
        // See coding-standards → swift/01-SwiftConventions.md §Testing for the authoritative rule.
        let hasTestAttribute = node.attributes.contains { attr in
            if case let .attribute(a) = attr,
               let ident = a.attributeName.as(IdentifierTypeSyntax.self)
            {
                return ident.name.text == "Test"
            }
            return false
        }
        if hasTestAttribute {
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
