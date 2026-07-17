import InductiveKeyPathSyntax
import SwiftSyntax

public extension ExprSyntax {
    /// Builds an `InductiveCasePath(...)` expression from a root type name and
    /// the post-drain component list (already stripped of the `Cases` prefix).
    ///
    /// Mirrors `ExprSyntax(inductiveKeyPath:components:)` but emits
    /// `InductiveCasePath` initializer calls and uses `\Root.Cases.caseName`
    /// as the anchor rather than `\Root.caseName`.
    init(inductiveCasePath root: String?, components: [String]) {
        precondition(!components.isEmpty)
        let (effectiveRoot, props) = ExprSyntax.drainUppercasePrefix(root: root, from: components)
        guard let er = effectiveRoot else {
            self = ExprSyntax.inductiveCasePathBody(
                head: ExprSyntax(relativeKeyPath: props[0]), props: props
            )
            return
        }
        guard !props.isEmpty else {
            self = ExprSyntax(inductiveCasePathLeaf: ExprSyntax(identityKeyPath: er), name: "self")
            return
        }
        self = ExprSyntax.inductiveCasePathBody(
            head: ExprSyntax(absoluteKeyPath: er, component: props[0]), props: props
        )
    }
}

// MARK: - Internal syntax helpers

extension ExprSyntax {
    private static func drainUppercasePrefix(
        root: String?, from components: [String]
    ) -> (effectiveRoot: String?, props: [String]) {
        guard root != nil else { return (root, components) }
        var effectiveRoot = root
        var idx = 0
        while idx < components.count, components[idx].first?.isUppercase == true {
            effectiveRoot = effectiveRoot.map { "\($0).\(components[idx])" }
            idx += 1
        }
        return (effectiveRoot, Array(components[idx...]))
    }

    private static func inductiveCasePathBody(head: ExprSyntax, props: [String]) -> ExprSyntax {
        switch props.count {
            case 1:
                ExprSyntax(inductiveCasePathLeaf: head, name: props[0])
            case 2:
                ExprSyntax(
                    inductiveCasePathTwoHops: head,
                    headName: props[0],
                    tailKey: ExprSyntax(relativeKeyPath: props[1]),
                    tailName: props[1]
                )
            default:
                ExprSyntax(
                    inductiveCasePathBranch: head,
                    headName: props[0],
                    tail: ExprSyntax(inductiveCasePath: nil, components: Array(props.dropFirst()))
                )
        }
    }

    init(inductiveCasePathLeaf anchor: ExprSyntax, name: String) {
        self = ExprSyntax(FunctionCallExprSyntax(
            calledExpression: ExprSyntax(DeclReferenceExprSyntax(
                baseName: .identifier("InductiveCasePath")
            )),
            leftParen: .leftParenToken(),
            arguments: LabeledExprListSyntax([
                LabeledExprSyntax(
                    label: .identifier("casePath"),
                    colon: .colonToken(trailingTrivia: .spaces(1)),
                    expression: anchor,
                    trailingComma: .commaToken(trailingTrivia: .spaces(1))
                ),
                LabeledExprSyntax(
                    label: .identifier("name"),
                    colon: .colonToken(trailingTrivia: .spaces(1)),
                    expression: ExprSyntax(StringLiteralExprSyntax(
                        openingQuote: .stringQuoteToken(),
                        segments: StringLiteralSegmentListSyntax([
                            .stringSegment(StringSegmentSyntax(
                                content: .stringSegment(name)
                            )),
                        ]),
                        closingQuote: .stringQuoteToken()
                    ))
                ),
            ]),
            rightParen: .rightParenToken()
        ))
    }

    init(
        inductiveCasePathTwoHops head: ExprSyntax,
        headName: String,
        tailKey: ExprSyntax,
        tailName: String
    ) {
        self = ExprSyntax(FunctionCallExprSyntax(
            calledExpression: ExprSyntax(DeclReferenceExprSyntax(
                baseName: .identifier("InductiveCasePath")
            )),
            leftParen: .leftParenToken(),
            arguments: LabeledExprListSyntax([
                LabeledExprSyntax(
                    expression: head,
                    trailingComma: .commaToken(trailingTrivia: .spaces(1))
                ),
                LabeledExprSyntax(
                    label: .identifier("name"),
                    colon: .colonToken(trailingTrivia: .spaces(1)),
                    expression: ExprSyntax(StringLiteralExprSyntax(
                        openingQuote: .stringQuoteToken(),
                        segments: StringLiteralSegmentListSyntax([
                            .stringSegment(StringSegmentSyntax(
                                content: .stringSegment(headName)
                            )),
                        ]),
                        closingQuote: .stringQuoteToken()
                    )),
                    trailingComma: .commaToken(trailingTrivia: .spaces(1))
                ),
                LabeledExprSyntax(
                    expression: tailKey,
                    trailingComma: .commaToken(trailingTrivia: .spaces(1))
                ),
                LabeledExprSyntax(
                    label: .identifier("name"),
                    colon: .colonToken(trailingTrivia: .spaces(1)),
                    expression: ExprSyntax(StringLiteralExprSyntax(
                        openingQuote: .stringQuoteToken(),
                        segments: StringLiteralSegmentListSyntax([
                            .stringSegment(StringSegmentSyntax(
                                content: .stringSegment(tailName)
                            )),
                        ]),
                        closingQuote: .stringQuoteToken()
                    ))
                ),
            ]),
            rightParen: .rightParenToken()
        ))
    }

    init(inductiveCasePathBranch head: ExprSyntax, headName: String, tail: ExprSyntax) {
        self = ExprSyntax(FunctionCallExprSyntax(
            calledExpression: ExprSyntax(DeclReferenceExprSyntax(
                baseName: .identifier("InductiveCasePath")
            )),
            leftParen: .leftParenToken(),
            arguments: LabeledExprListSyntax([
                LabeledExprSyntax(
                    expression: head,
                    trailingComma: .commaToken(trailingTrivia: .spaces(1))
                ),
                LabeledExprSyntax(
                    label: .identifier("name"),
                    colon: .colonToken(trailingTrivia: .spaces(1)),
                    expression: ExprSyntax(StringLiteralExprSyntax(
                        openingQuote: .stringQuoteToken(),
                        segments: StringLiteralSegmentListSyntax([
                            .stringSegment(StringSegmentSyntax(
                                content: .stringSegment(headName)
                            )),
                        ]),
                        closingQuote: .stringQuoteToken()
                    )),
                    trailingComma: .commaToken(trailingTrivia: .spaces(1))
                ),
                LabeledExprSyntax(expression: tail),
            ]),
            rightParen: .rightParenToken()
        ))
    }
}
