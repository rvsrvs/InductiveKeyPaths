import SwiftSyntax

protocol LintRule {
    func violations(in tree: SourceFileSyntax, file: String, converter: SourceLocationConverter) -> [Violation]
}
