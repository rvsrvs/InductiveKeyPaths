import InductiveKeyPathSyntax
import SwiftSyntax

public extension ExprSyntax {
    /// Builds an `InductiveCasePath.Leaf` / `InductiveCasePath.Branch` expression from a root
    /// type name and the post-drain component list (already stripped of the `Cases` prefix).
    ///
    /// Mirrors `ExprSyntax(inductiveKeyPath:components:)` but emits GADT case-path
    /// initializer calls and uses `\Root.Cases.caseName` as the anchor.
    ///
    /// The first hop's token enum is qualified with the **original root type name** (before
    /// the `Cases` prefix drain) so that `Root.XxxHop` resolves at the call site. The original
    /// root is passed as `originalRoot`; subsequent hops' tokens are bare (the macro cannot
    /// infer intermediate enum types without type-checking the key path).
    init(inductiveCasePath root: String?, components: [String]) {
        precondition(!components.isEmpty)
        let (effectiveRoot, props) = ExprSyntax.drainUppercasePrefix(root: root, from: components)
        // Determine the bare root type name (strip the ".Cases" suffix that drain appended).
        // e.g. "Root1.Cases" → "Root1"
        let bareRoot: String? = root.map { r in
            if r.hasSuffix(".Cases") {
                return String(r.dropLast(".Cases".count))
            }
            return r
        }
        guard let er = effectiveRoot else {
            self = ExprSyntax.inductiveCasePathBody(
                head: ExprSyntax(relativeKeyPath: props[0]), props: props, qualifiedRootForFirstHop: nil
            )
            return
        }
        guard !props.isEmpty else {
            self = ExprSyntax(inductiveCasePathLeaf: ExprSyntax(identityKeyPath: er), hopTypeName: "SelfHop")
            return
        }
        self = ExprSyntax.inductiveCasePathBody(
            head: ExprSyntax(absoluteKeyPath: er, component: props[0]),
            props: props,
            qualifiedRootForFirstHop: bareRoot
        )
    }

    /// Builds an `InductiveCasePath.Leaf` expression for a single-hop case path from an
    /// enum's macro-generated `{CaseName}Path` struct context.
    ///
    /// Unlike `init(inductiveCasePath:components:)`, this entry point is used when the
    /// case name is already known and the anchor must be spelled `\Root.Cases.caseName`
    /// (rather than draining `Cases` from the component list).
    ///
    /// The hop token is qualified as `Root.{CaseName}Hop` so it resolves from within the nested
    /// `{CaseName}Path` struct's static member initializer, where bare sibling-type names are not
    /// automatically in scope.
    init(inductiveCasePathStruct root: String, caseName: String) {
        let anchor = ExprSyntax(casePathKeyPath: root, caseName: caseName)
        let qualifiedHopTypeName = "\(root).\(caseName.upperCamelCased)Hop"
        let prismWitnessTypeName = "\(root)._\(caseName.upperCamelCased)Prism"
        self = ExprSyntax(
            inductiveCasePathLeaf: anchor,
            hopTypeName: qualifiedHopTypeName,
            prismWitnessTypeName: prismWitnessTypeName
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

    /// Builds the GADT case-path expression for `props` starting from `head`.
    ///
    /// `qualifiedRootForFirstHop`: when non-nil, the first hop's token is qualified as
    /// `Root.XxxHop` so it resolves when the `@Prism` macro placed it as a member of `Root`.
    /// Subsequent hops' tokens are bare (intermediate types are not known at macro expansion time).
    private static func inductiveCasePathBody(
        head: ExprSyntax,
        props: [String],
        qualifiedRootForFirstHop: String? = nil
    ) -> ExprSyntax {
        let firstHopName = if let root = qualifiedRootForFirstHop {
            "\(root).\(props[0].upperCamelCased)Hop"
        } else {
            "\(props[0].upperCamelCased)Hop"
        }
        let prismWitnessTypeName: String? = qualifiedRootForFirstHop.map { root in
            "\(root)._\(props[0].upperCamelCased)Prism"
        }
        switch props.count {
            case 1:
                return ExprSyntax(
                    inductiveCasePathLeaf: head,
                    hopTypeName: firstHopName,
                    prismWitnessTypeName: prismWitnessTypeName
                )
            default:
                return ExprSyntax(
                    inductiveCasePathBranch: head,
                    headHopTypeName: firstHopName,
                    prismWitnessTypeName: prismWitnessTypeName,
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

    init(inductiveCasePathLeaf anchor: ExprSyntax, hopTypeName: String, prismWitnessTypeName: String? = nil) {
        var args: [LabeledExprSyntax] = [
            LabeledExprSyntax(
                label: .identifier("casePath"),
                colon: .colonToken(trailingTrivia: .spaces(1)),
                expression: anchor,
                trailingComma: .commaToken(trailingTrivia: .spaces(1))
            ),
            LabeledExprSyntax(
                label: .identifier("hopID"),
                colon: .colonToken(trailingTrivia: .spaces(1)),
                expression: ExprSyntax(hopIDExpr: hopTypeName),
                trailingComma: prismWitnessTypeName.map { _ in .commaToken(trailingTrivia: .spaces(1)) }
            ),
        ]
        if let witnessName = prismWitnessTypeName {
            args.append(LabeledExprSyntax(
                label: .identifier("prismWitness"),
                colon: .colonToken(trailingTrivia: .spaces(1)),
                expression: ExprSyntax.prismWitnessExpr(witnessName)
            ))
        }
        self = ExprSyntax(FunctionCallExprSyntax(
            calledExpression: ExprSyntax(MemberAccessExprSyntax(
                base: ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier("InductiveCasePath"))),
                period: .periodToken(),
                name: .identifier("Leaf")
            )),
            leftParen: .leftParenToken(),
            arguments: LabeledExprListSyntax(args),
            rightParen: .rightParenToken()
        ))
    }

    init(
        inductiveCasePathBranch head: ExprSyntax,
        headHopTypeName: String,
        prismWitnessTypeName: String? = nil,
        tail: ExprSyntax
    ) {
        var args: [LabeledExprSyntax] = [
            LabeledExprSyntax(
                label: .identifier("casePath"),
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
        ]
        if let witnessName = prismWitnessTypeName {
            args.append(LabeledExprSyntax(
                label: .identifier("prismWitness"),
                colon: .colonToken(trailingTrivia: .spaces(1)),
                expression: ExprSyntax.prismWitnessExpr(witnessName),
                trailingComma: .commaToken(trailingTrivia: .spaces(1))
            ))
        }
        args.append(LabeledExprSyntax(
            label: .identifier("tail"),
            colon: .colonToken(trailingTrivia: .spaces(1)),
            expression: tail
        ))
        self = ExprSyntax(FunctionCallExprSyntax(
            calledExpression: ExprSyntax(MemberAccessExprSyntax(
                base: ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier("InductiveCasePath"))),
                period: .periodToken(),
                name: .identifier("Branch")
            )),
            leftParen: .leftParenToken(),
            arguments: LabeledExprListSyntax(args),
            rightParen: .rightParenToken()
        ))
    }

    private static func prismWitnessExpr(_ typeName: String) -> ExprSyntax {
        let parts = typeName.split(separator: ".").map(String.init)
        var base = ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier(parts[0])))
        for part in parts.dropFirst() {
            base = ExprSyntax(MemberAccessExprSyntax(
                base: base,
                period: .periodToken(),
                name: .identifier(part)
            ))
        }
        let selfExpr = ExprSyntax(MemberAccessExprSyntax(
            base: base,
            period: .periodToken(),
            name: .keyword(.self)
        ))
        return ExprSyntax(FunctionCallExprSyntax(
            calledExpression: ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier("AnyPrismWitness"))),
            leftParen: .leftParenToken(),
            arguments: LabeledExprListSyntax([
                LabeledExprSyntax(expression: selfExpr),
            ]),
            rightParen: .rightParenToken()
        ))
    }
}
