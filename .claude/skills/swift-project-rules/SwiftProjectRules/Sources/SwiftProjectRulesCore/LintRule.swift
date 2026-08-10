import SwiftSyntax

public protocol LintRule {
    func violations(in tree: SourceFileSyntax, file: String, converter: SourceLocationConverter) -> [Violation]
}
