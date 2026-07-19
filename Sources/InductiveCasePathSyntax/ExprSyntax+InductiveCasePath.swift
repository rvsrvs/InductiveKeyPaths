import InductiveKeyPathSyntax
import SwiftSyntax

public extension ExprSyntax {
    /// Builds an `InductiveCasePath.Leaf` / `InductiveCasePath.Branch` expression from a root
    /// type name and the post-drain component list (already stripped of the `Cases` prefix).
    ///
    /// Mirrors `ExprSyntax(inductiveKeyPath:components:)` but emits GADT case-path
    /// initializer calls and uses `\Root.Cases.caseName` as the anchor.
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

    /// Builds an `InductiveCasePath.Leaf` expression for a single-hop case path from an
    /// enum's macro-generated `{CaseName}Path` struct context.
    ///
    /// Unlike `init(inductiveCasePath:components:)`, this entry point is used when the
    /// case name is already known and the anchor must be spelled `\Root.Cases.caseName`
    /// (rather than draining `Cases` from the component list).
    init(inductiveCasePathStruct root: String, caseName: String) {
        let anchor = ExprSyntax(casePathKeyPath: root, caseName: caseName)
        self = ExprSyntax(inductiveCasePathLeaf: anchor, name: caseName)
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
            default:
                ExprSyntax(
                    inductiveCasePathBranch: head,
                    headName: props[0],
                    tail: ExprSyntax(inductiveCasePath: nil, components: Array(props.dropFirst()))
                )
        }
    }

    /// `\Root.Cases.caseName` — the `CasePath<Root, Value>` anchor used in `InductiveCasePath` nodes.
    init(casePathKeyPath root: String, caseName: String) {
        self = ExprSyntax(KeyPathExprSyntax(
            root: TypeSyntax(dottedName: root),
            components: KeyPathComponentListSyntax([
                KeyPathComponentSyntax(
                    period: .periodToken(),
                    component: .property(KeyPathPropertyComponentSyntax(
                        declName: DeclReferenceExprSyntax(baseName: .identifier("Cases"))
                    ))
                ),
                KeyPathComponentSyntax(
                    period: .periodToken(),
                    component: .property(KeyPathPropertyComponentSyntax(
                        declName: DeclReferenceExprSyntax(baseName: .identifier(caseName))
                    ))
                ),
            ])
        ))
    }

    init(inductiveCasePathLeaf anchor: ExprSyntax, name: String) {
        self = ExprSyntax(FunctionCallExprSyntax(
            calledExpression: ExprSyntax(MemberAccessExprSyntax(
                base: ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier("InductiveCasePath"))),
                period: .periodToken(),
                name: .identifier("Leaf")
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

    init(inductiveCasePathBranch head: ExprSyntax, headName: String, tail: ExprSyntax) {
        self = ExprSyntax(FunctionCallExprSyntax(
            calledExpression: ExprSyntax(MemberAccessExprSyntax(
                base: ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier("InductiveCasePath"))),
                period: .periodToken(),
                name: .identifier("Branch")
            )),
            leftParen: .leftParenToken(),
            arguments: LabeledExprListSyntax([
                LabeledExprSyntax(
                    label: .identifier("casePath"),
                    colon: .colonToken(trailingTrivia: .spaces(1)),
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
                    label: .identifier("tail"),
                    colon: .colonToken(trailingTrivia: .spaces(1)),
                    expression: tail
                ),
            ]),
            rightParen: .rightParenToken()
        ))
    }
}
