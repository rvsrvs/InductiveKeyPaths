import SwiftSyntax

public struct NoObjcAttributeRule: LintRule {
    public init() {}
    public func violations(in tree: SourceFileSyntax, file: String, converter: SourceLocationConverter) -> [Violation] {
        let visitor = NoObjcAttributeVisitor(file: file, converter: converter)
        visitor.walk(tree)
        return visitor.violations
    }
}

private let prohibitedAttributes: Set = [
    "objc",
    "dynamicMemberLookup",
    "NSManaged",
    "objcMembers",
]

private final class NoObjcAttributeVisitor: BaseVisitor {
    override func visit(_ node: AttributeSyntax) -> SyntaxVisitorContinueKind {
        let name = node.attributeName.trimmedDescription
        if prohibitedAttributes.contains(name) {
            addViolation(
                at: node,
                ruleID: "no-objc-runtime",
                fix: "Remove @\(name) — use pure Swift types without Objective-C runtime dependency"
            )
        }
        return .skipChildren
    }

    override func visit(_ node: InheritedTypeSyntax) -> SyntaxVisitorContinueKind {
        let name = node.type.trimmedDescription
        if name == "NSObject" {
            addViolation(
                at: node,
                ruleID: "no-objc-runtime",
                fix: "Remove NSObject inheritance — use pure Swift struct or actor instead"
            )
        }
        return .visitChildren
    }
}
