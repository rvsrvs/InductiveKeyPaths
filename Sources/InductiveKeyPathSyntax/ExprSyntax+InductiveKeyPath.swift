import SwiftSyntax

public extension ExprSyntax {
    /// Primary entry point — mirrors InductiveMacro.generate(root:components:).
    init(inductiveKeyPath root: String?, components: [String]) {
        precondition(!components.isEmpty)
        // Drain consecutive uppercase-leading components into the effective root.
        // SwiftSyntax emits them as components rather than as the root type.
        var effectiveRoot = root
        var props = components
        if root != nil {
            var idx = 0
            while idx < props.count, props[idx].first?.isUppercase == true {
                effectiveRoot = effectiveRoot.map { "\($0).\(props[idx])" }
                idx += 1
            }
            props = Array(props[idx...])
        }
        if effectiveRoot != root, let effectiveRoot {
            // Consumed a type prefix: use identity-branch form so Next is the member type.
            let anchor = ExprSyntax(identityKeyPath: effectiveRoot)
            if props.isEmpty {
                self = ExprSyntax(inductiveKeyPathLeaf: anchor, name: "self")
                return
            }
            if props.count == 1 {
                self = ExprSyntax(
                    inductiveKeyPathTwoHops: anchor,
                    headName: "self",
                    tailKey: ExprSyntax(relativeKeyPath: props[0]),
                    tailName: props[0]
                )
                return
            }
            self = ExprSyntax(
                inductiveKeyPathBranch: anchor,
                headName: "self",
                tail: ExprSyntax(inductiveKeyPath: nil, components: props)
            )
            return
        }
        // Build the head key path — absolute when root is set, relative for recursive tail calls.
        let head = if let r = effectiveRoot {
            ExprSyntax(absoluteKeyPath: r, component: components[0])
        } else {
            ExprSyntax(relativeKeyPath: components[0])
        }
        switch components.count {
            case 1:
                self = ExprSyntax(inductiveKeyPathLeaf: head, name: components[0])
            case 2:
                self = ExprSyntax(
                    inductiveKeyPathTwoHops: head,
                    headName: components[0],
                    tailKey: ExprSyntax(relativeKeyPath: components[1]),
                    tailName: components[1]
                )
            default:
                self = ExprSyntax(
                    inductiveKeyPathBranch: head,
                    headName: components[0],
                    tail: ExprSyntax(inductiveKeyPath: nil, components: Array(components.dropFirst()))
                )
        }
    }

    /// Replaces ExprSyntax(stringLiteral: "fatalError()").
    static var fatalErrorPlaceholder: ExprSyntax {
        ExprSyntax(FunctionCallExprSyntax(
            calledExpression: ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier("fatalError"))),
            leftParen: .leftParenToken(),
            arguments: LabeledExprListSyntax([]),
            rightParen: .rightParenToken()
        ))
    }

    /// \\Root.a.b.c — multi-component absolute key path for use in extension members
    init(absoluteKeyPath root: String, components: [String]) {
        precondition(!components.isEmpty)
        self = ExprSyntax(KeyPathExprSyntax(
            root: TypeSyntax(dottedName: root),
            components: KeyPathComponentListSyntax(components.map { comp in
                KeyPathComponentSyntax(
                    period: .periodToken(),
                    component: .property(KeyPathPropertyComponentSyntax(
                        declName: DeclReferenceExprSyntax(baseName: .identifier(comp))
                    ))
                )
            })
        ))
    }

    /// \\Root.self — identity path used in extension conformance members
    init(identityKeyPath root: String) {
        self = ExprSyntax(KeyPathExprSyntax(
            root: TypeSyntax(dottedName: root),
            components: KeyPathComponentListSyntax([
                KeyPathComponentSyntax(
                    period: .periodToken(),
                    component: .property(KeyPathPropertyComponentSyntax(
                        declName: DeclReferenceExprSyntax(baseName: .identifier("self"))
                    ))
                ),
            ])
        ))
    }
}

// MARK: - Internal syntax helpers

extension ExprSyntax {
    // InductiveKeyPath(keyPath: <anchor>, name: "<name>")
    init(inductiveKeyPathLeaf anchor: ExprSyntax, name: String) {
        self = ExprSyntax(FunctionCallExprSyntax(
            calledExpression: ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier("InductiveKeyPath"))),
            leftParen: .leftParenToken(),
            arguments: LabeledExprListSyntax([
                LabeledExprSyntax(
                    label: .identifier("keyPath"),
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
                            .stringSegment(StringSegmentSyntax(content: .stringSegment(name))),
                        ]),
                        closingQuote: .stringQuoteToken()
                    ))
                ),
            ]),
            rightParen: .rightParenToken()
        ))
    }

    /// InductiveKeyPath(<head>, name: "<headName>", <tailKey>, name: "<tailName>")
    init(inductiveKeyPathTwoHops head: ExprSyntax, headName: String, tailKey: ExprSyntax, tailName: String) {
        self = ExprSyntax(FunctionCallExprSyntax(
            calledExpression: ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier("InductiveKeyPath"))),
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
                            .stringSegment(StringSegmentSyntax(content: .stringSegment(headName))),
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
                            .stringSegment(StringSegmentSyntax(content: .stringSegment(tailName))),
                        ]),
                        closingQuote: .stringQuoteToken()
                    ))
                ),
            ]),
            rightParen: .rightParenToken()
        ))
    }

    /// InductiveKeyPath(<head>, name: "<headName>", <tail>)
    init(inductiveKeyPathBranch head: ExprSyntax, headName: String, tail: ExprSyntax) {
        self = ExprSyntax(FunctionCallExprSyntax(
            calledExpression: ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier("InductiveKeyPath"))),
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
                            .stringSegment(StringSegmentSyntax(content: .stringSegment(headName))),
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

    /// \\Root.component
    public init(absoluteKeyPath root: String, component: String) {
        self = ExprSyntax(KeyPathExprSyntax(
            root: TypeSyntax(dottedName: root),
            components: KeyPathComponentListSyntax([
                KeyPathComponentSyntax(
                    period: .periodToken(),
                    component: .property(KeyPathPropertyComponentSyntax(
                        declName: DeclReferenceExprSyntax(baseName: .identifier(component))
                    ))
                ),
            ])
        ))
    }

    /// \\.component
    public init(relativeKeyPath component: String) {
        self = ExprSyntax(KeyPathExprSyntax(
            components: KeyPathComponentListSyntax([
                KeyPathComponentSyntax(
                    period: .periodToken(),
                    component: .property(KeyPathPropertyComponentSyntax(
                        declName: DeclReferenceExprSyntax(baseName: .identifier(component))
                    ))
                ),
            ])
        ))
    }
}
