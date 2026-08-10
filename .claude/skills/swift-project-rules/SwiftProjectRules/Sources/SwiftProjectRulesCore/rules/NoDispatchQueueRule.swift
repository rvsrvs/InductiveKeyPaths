import SwiftSyntax

public struct NoDispatchQueueRule: LintRule {
    public init() {}
    public func violations(in tree: SourceFileSyntax, file: String, converter: SourceLocationConverter) -> [Violation] {
        let visitor = NoDispatchQueueVisitor(file: file, converter: converter)
        visitor.walk(tree)
        return visitor.violations
    }
}

private let prohibitedTypes: Set = [
    "DispatchQueue",
    "DispatchGroup",
    "DispatchSemaphore",
    "NSString",
    "NSArray",
    "NSDictionary",
    "NSSet",
]

private final class NoDispatchQueueVisitor: BaseVisitor {
    private static func fix(for name: String) -> String {
        switch name {
            case "DispatchQueue", "DispatchGroup", "DispatchSemaphore":
                "Replace \(name) with structured concurrency (async/await, TaskGroup, actor)"
            default:
                "Replace \(name) with the Swift-native equivalent (String, Array, Dictionary, Set)"
        }
    }

    /// Catches type annotations: var q: DispatchQueue
    override func visit(_ node: IdentifierTypeSyntax) -> SyntaxVisitorContinueKind {
        let name = node.name.text
        if prohibitedTypes.contains(name) {
            addViolation(at: node, ruleID: "no-prohibited-type", fix: Self.fix(for: name))
        }
        return .visitChildren
    }

    /// Catches expression references: DispatchQueue.main, NSString(...)
    override func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
        let name = node.baseName.text
        if prohibitedTypes.contains(name) {
            addViolation(at: node, ruleID: "no-prohibited-type", fix: Self.fix(for: name))
        }
        return .visitChildren
    }
}
