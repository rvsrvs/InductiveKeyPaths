import SwiftSyntax

public extension ExprSyntax {
    /// Primary entry point — generates nested GADT struct constructors.
    ///
    /// `namespace` selects the GADT family the `Leaf`/`Branch` constructors are emitted into —
    /// `"InductiveKeyPath"` (read-only, the default) or `"InductiveWritableKeyPath"` (the lens
    /// family). It is threaded through every recursive tail call and down into the internal
    /// `inductiveKeyPathLeaf`/`inductiveKeyPathBranch` helpers.
    // swiftlint:disable:next function_body_length
    init(inductiveKeyPath root: String?, components: [String], namespace: String = "InductiveKeyPath") {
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
                self = ExprSyntax(inductiveKeyPathLeaf: anchor, hopTypeName: "SelfHop", namespace: namespace)
                return
            }
            if props.count == 1 {
                self = ExprSyntax(
                    inductiveKeyPathBranch: anchor,
                    headHopTypeName: "SelfHop",
                    tail: ExprSyntax(
                        inductiveKeyPathLeaf: ExprSyntax(relativeKeyPath: props[0]),
                        hopTypeName: "\(props[0].upperCamelCased)Hop",
                        namespace: namespace
                    ),
                    namespace: namespace
                )
                return
            }
            self = ExprSyntax(
                inductiveKeyPathBranch: anchor,
                headHopTypeName: "SelfHop",
                tail: ExprSyntax(inductiveKeyPath: nil, components: props, namespace: namespace),
                namespace: namespace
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
                self = ExprSyntax(
                    inductiveKeyPathLeaf: head,
                    hopTypeName: "\(components[0].upperCamelCased)Hop",
                    namespace: namespace
                )
            default:
                self = ExprSyntax(
                    inductiveKeyPathBranch: head,
                    headHopTypeName: "\(components[0].upperCamelCased)Hop",
                    tail: ExprSyntax(
                        inductiveKeyPath: nil,
                        components: Array(components.dropFirst()),
                        namespace: namespace
                    ),
                    namespace: namespace
                )
        }
    }

    /// Returns the hop type names that `init(inductiveKeyPath:components:namespace:)` will reference,
    /// in the order they appear from outermost to innermost hop.
    ///
    /// These are the `XxxHop` enum names the caller should generate as `public enum XxxHop {}` inside
    /// the extension so the `PathHopID(XxxHop.self)` expressions in the expanded code resolve. A
    /// `"SelfHop"` entry appears when an uppercase prefix drain introduces an identity hop.
    static func hopTypeNames(root: String?, components: [String]) -> [String] {
        guard !components.isEmpty else { return [] }
        var effectiveRoot = root
        var props = components
        var consumed = false
        if root != nil {
            var idx = 0
            while idx < props.count, props[idx].first?.isUppercase == true {
                effectiveRoot = effectiveRoot.map { "\($0).\(props[idx])" }
                idx += 1
            }
            if idx > 0 {
                consumed = true
                props = Array(props[idx...])
            }
        }
        var names: [String] = []
        if consumed {
            names.append("SelfHop")
        }
        for prop in props {
            names.append("\(prop.upperCamelCased)Hop")
        }
        return names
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
    // <namespace>.Leaf(step: <anchor>, hopID: PathHopID(<hopTypeName>.self))
    init(inductiveKeyPathLeaf anchor: ExprSyntax, hopTypeName: String, namespace: String) {
        self = ExprSyntax(FunctionCallExprSyntax(
            calledExpression: ExprSyntax(MemberAccessExprSyntax(
                base: ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier(namespace))),
                period: .periodToken(),
                name: .identifier("Leaf")
            )),
            leftParen: .leftParenToken(),
            arguments: LabeledExprListSyntax([
                LabeledExprSyntax(
                    label: .identifier("step"),
                    colon: .colonToken(trailingTrivia: .spaces(1)),
                    expression: anchor,
                    trailingComma: .commaToken(trailingTrivia: .spaces(1))
                ),
                LabeledExprSyntax(
                    label: .identifier("hopID"),
                    colon: .colonToken(trailingTrivia: .spaces(1)),
                    expression: ExprSyntax(hopIDExpr: hopTypeName)
                ),
            ]),
            rightParen: .rightParenToken()
        ))
    }

    /// <namespace>.Branch(step: <head>, hopID: PathHopID(<headHopTypeName>.self), tail: <tail>)
    init(inductiveKeyPathBranch head: ExprSyntax, headHopTypeName: String, tail: ExprSyntax, namespace: String) {
        self = ExprSyntax(FunctionCallExprSyntax(
            calledExpression: ExprSyntax(MemberAccessExprSyntax(
                base: ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier(namespace))),
                period: .periodToken(),
                name: .identifier("Branch")
            )),
            leftParen: .leftParenToken(),
            arguments: LabeledExprListSyntax([
                LabeledExprSyntax(
                    label: .identifier("step"),
                    colon: .colonToken(trailingTrivia: .spaces(1)),
                    expression: head,
                    trailingComma: .commaToken(trailingTrivia: .spaces(1))
                ),
                LabeledExprSyntax(
                    label: .identifier("hopID"),
                    colon: .colonToken(trailingTrivia: .spaces(1)),
                    expression: ExprSyntax(hopIDExpr: headHopTypeName),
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

    /// PathHopID(<hopTypeName>.self) — the hop identity expression used in Leaf/Branch construction.
    ///
    /// `hopTypeName` may be a dotted name such as `"Status.ActiveHop"` — it is resolved into a
    /// chained `MemberAccessExprSyntax` so the generated expression parses correctly.
    public init(hopIDExpr hopTypeName: String) {
        let base = ExprSyntax(dottedName: hopTypeName)
        let metaExpr = ExprSyntax(MemberAccessExprSyntax(
            base: base,
            period: .periodToken(),
            name: .identifier("self")
        ))
        self = ExprSyntax(FunctionCallExprSyntax(
            calledExpression: ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier("PathHopID"))),
            leftParen: .leftParenToken(),
            arguments: LabeledExprListSyntax([
                LabeledExprSyntax(expression: metaExpr),
            ]),
            rightParen: .rightParenToken()
        ))
    }

    /// Builds an `ExprSyntax` for a dot-separated name such as `"A.B.C"`.
    ///
    /// A single-component name produces a `DeclReferenceExprSyntax`; each additional component
    /// produces a `MemberAccessExprSyntax` wrapping the previous result.
    init(dottedName name: String) {
        let parts = name.split(separator: ".").map(String.init)
        precondition(!parts.isEmpty)
        var result = ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier(parts[0])))
        for part in parts.dropFirst() {
            result = ExprSyntax(MemberAccessExprSyntax(
                base: result,
                period: .periodToken(),
                name: .identifier(part)
            ))
        }
        self = result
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
