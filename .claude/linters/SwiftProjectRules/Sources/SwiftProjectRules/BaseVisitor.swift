import SwiftSyntax

class BaseVisitor: SyntaxVisitor {
    let file: String
    let converter: SourceLocationConverter
    var violations: [Violation] = []

    init(file: String, converter: SourceLocationConverter) {
        self.file = file
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    func addViolation(at node: some SyntaxProtocol, ruleID: String, fix: String) {
        let loc = node.startLocation(converter: converter)
        violations.append(Violation(
            file: file,
            line: loc.line,
            column: loc.column,
            ruleID: ruleID,
            code: node.trimmedDescription,
            fix: fix
        ))
    }
}
