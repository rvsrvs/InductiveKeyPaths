// swiftlint:disable file_length
// Rationale: §4.4.7 requires all SwiftSyntax-returning helpers to live as extension initializers
// on their return type. The IIFE builder family (read-only + writable) and all sub-expression
// builders for `DeclSyntax`, `ExprSyntax` hop-ID, hop-step, and spine expressions naturally
// colocate in this file — splitting would fragment a cohesive construction vocabulary.
// Plan: 2026-08-11-inductive-macro-dependent-hop-rewrite (Phase 3 added inductiveWritableKeyPathIIFE).
import SwiftSyntax

public extension ExprSyntax {
    /// Attached-macro path entry point — generates nested GADT struct constructors.
    ///
    /// Used by `@Lens`/`@Prism` attached macros where hop enum types are in scope inside
    /// the emitted extension. For freestanding `#inductive` use
    /// `init(inductiveKeyPathIIFE:components:namespace:)` instead, which wraps the
    /// spine in an IIFE closure and resolves hop IDs via `DependentHop` chaining.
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

    /// Freestanding-macro entry point — wraps the GADT spine in an IIFE closure.
    ///
    /// Emits:
    /// ```swift
    /// {
    ///     struct _H0: DependentHop, @unchecked Sendable {
    ///         nonisolated(unsafe) static let value: KeyPath<Root, _> = \Root.prop0
    ///     }
    ///     struct _H1: DependentHop, @unchecked Sendable {
    ///         nonisolated(unsafe) static let value: KeyPath<_H0.Value, _> = \_H0.Value.prop1
    ///     }
    ///     return Namespace.Branch(step: _H0.value, hopID: PathHopID(Root.Prop0Hop.self),
    ///         tail: Namespace.Leaf(step: _H1.value, hopID: PathHopID(_H0.Value.Prop1Hop.self)))
    /// }()
    /// ```
    ///
    /// The IIFE closure prevents `_H0`/`_H1` struct names from colliding when multiple
    /// `#inductive` calls appear in the same source file. Each expansion gets its own scope.
    ///
    /// - Requires: `root` is non-nil and `components` is non-empty (validated by the
    ///   parse pass before this initializer is called).
    init(inductiveKeyPathIIFE root: String, components: [String], namespace: String = "InductiveKeyPath") {
        self.init(inductiveIIFEClosure: root, components: components, namespace: namespace, writable: false)
    }

    /// Freestanding-macro entry point for `#inductiveWritable` — wraps the GADT spine in an IIFE
    /// closure using `DependentWritableHop` and `WritableKeyPath<Root, _>`.
    ///
    /// Identical to `init(inductiveKeyPathIIFE:components:namespace:)` except the local hop structs
    /// conform to `DependentWritableHop` (instead of `DependentHop`) and their `value` property is
    /// typed `WritableKeyPath<Root, _>` (instead of `KeyPath<Root, _>`). Cross-family hop ID equality
    /// is preserved because both builders emit `PathHopID({Root}.{Cap}Hop.self)` for the same tokens.
    ///
    /// - Requires: `root` is non-nil and `components` is non-empty (validated by the
    ///   parse pass before this initializer is called).
    init(inductiveWritableKeyPathIIFE root: String, components: [String], namespace: String = "InductiveWritableKeyPath") {
        self.init(inductiveIIFEClosure: root, components: components, namespace: namespace, writable: true)
    }

    // Shared IIFE closure builder used by both the read-only and writable freestanding entry points.
    // `writable: true` substitutes `DependentWritableHop` / `WritableKeyPath`; `false` uses the
    // `DependentHop` / `KeyPath` variants. Everything else — hop-ID derivation, Leaf/Branch spine,
    // closure wrapping — is identical for both families.
    private init(inductiveIIFEClosure root: String, components: [String], namespace: String, writable: Bool) {
        precondition(!components.isEmpty)
        // Build N DeclSyntax items — one struct per hop.
        var structItems: [CodeBlockItemSyntax] = []
        for (index, prop) in components.enumerated() {
            let rootTypeExpr = index == 0 ? root : "_H\(index - 1).Value"
            let decl = DeclSyntax(dependentHopStruct: index, rootTypeExpr: rootTypeExpr, prop: prop, writable: writable)
            structItems.append(CodeBlockItemSyntax(item: .decl(decl)))
        }

        // Build the nested Leaf/Branch spine using _H{i}.value for steps.
        let spineExpr = ExprSyntax(
            inductiveIIFESpine: root,
            components: components,
            namespace: namespace,
            index: 0
        )

        // Build the return statement.
        let returnStmt = CodeBlockItemSyntax(
            item: .stmt(StmtSyntax(ReturnStmtSyntax(
                returnKeyword: .keyword(.return, trailingTrivia: .space),
                expression: spineExpr
            )))
        )

        // Assemble all statements.
        let allStatements = CodeBlockItemListSyntax(structItems + [returnStmt])

        // Wrap in a closure call: { ... }()
        let closure = ClosureExprSyntax(
            leftBrace: .leftBraceToken(trailingTrivia: .newline),
            statements: allStatements,
            rightBrace: .rightBraceToken(leadingTrivia: .newline)
        )
        let callExpr = FunctionCallExprSyntax(
            calledExpression: ExprSyntax(closure),
            leftParen: .leftParenToken(),
            arguments: LabeledExprListSyntax([]),
            rightParen: .rightParenToken()
        )
        self = ExprSyntax(callExpr)
    }

    /// Returns the hop type names for the attached-macro path (`@Lens`/`@Prism` peer generation).
    ///
    /// These are the `XxxHop` enum names the caller should generate as `public enum XxxHop {}` inside
    /// the extension so the `PathHopID(XxxHop.self)` expressions in the expanded code resolve. A
    /// `"SelfHop"` entry appears when an uppercase prefix drain introduces an identity hop.
    ///
    /// Used by `HopTypeDeclarationPass` on the attached-macro path, where hop enums are declared
    /// in the extension scope. Not used by the freestanding `#inductive` IIFE path, which derives
    /// hop IDs via `DependentHop` associated-type chaining without naming intermediate types.
    static func attachedMacroHopTypeNames(root: String?, components: [String]) -> [String] {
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

    /// Internal: recursively builds the nested Leaf/Branch spine for the IIFE form.
    ///
    /// Uses `_H{index}.value` for the `step:` argument and derives `hopID:` from the
    /// `DependentHop` associated-type chain (i=0 → `{Root}.{Cap}Hop.self`;
    /// i>0 → `_H{i-1}.Value.{Cap}Hop.self`).
    // swiftlint:disable:next function_body_length
    init(inductiveIIFESpine root: String, components: [String], namespace: String, index: Int) {
        precondition(!components.isEmpty)
        let prop = components[0]

        // step: _H{index}.value
        let stepExpr = ExprSyntax(hopStep: index)

        // hopID:
        let hopIDExprVal = if index == 0 {
            ExprSyntax(firstHopID: root, prop: prop)
        } else {
            ExprSyntax(chainedHopID: index - 1, prop: prop)
        }

        if components.count == 1 {
            // Leaf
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
                        expression: stepExpr,
                        trailingComma: .commaToken(trailingTrivia: .spaces(1))
                    ),
                    LabeledExprSyntax(
                        label: .identifier("hopID"),
                        colon: .colonToken(trailingTrivia: .spaces(1)),
                        expression: hopIDExprVal
                    ),
                ]),
                rightParen: .rightParenToken()
            ))
        } else {
            // Branch
            let tail = ExprSyntax(
                inductiveIIFESpine: root,
                components: Array(components.dropFirst()),
                namespace: namespace,
                index: index + 1
            )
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
                        expression: stepExpr,
                        trailingComma: .commaToken(trailingTrivia: .spaces(1))
                    ),
                    LabeledExprSyntax(
                        label: .identifier("hopID"),
                        colon: .colonToken(trailingTrivia: .spaces(1)),
                        expression: hopIDExprVal,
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
}

// MARK: - IIFE sub-expression builders (extension initializers per §4.4.7)

extension DeclSyntax {
    /// Emits a hop struct declaration for use in the IIFE body of `#inductive` or
    /// `#inductiveWritable` expansions.
    ///
    /// When `writable` is `false` (default — used by `#inductive`):
    /// ```swift
    /// struct _H{index}: DependentHop, @unchecked Sendable {
    ///     nonisolated(unsafe) static let value: KeyPath<{rootTypeExpr}, _> = \{rootTypeExpr}.{prop}
    /// }
    /// ```
    ///
    /// When `writable` is `true` (used by `#inductiveWritable`):
    /// ```swift
    /// struct _H{index}: DependentWritableHop, @unchecked Sendable {
    ///     nonisolated(unsafe) static let value: WritableKeyPath<{rootTypeExpr}, _> = \{rootTypeExpr}.{prop}
    /// }
    /// ```
    ///
    /// Both variants produce the same hop ID tokens (`PathHopID({Root}.{Cap}Hop.self)`), so
    /// cross-family `isSuperpath` comparisons remain valid.
    ///
    /// For `index == 0`: `rootTypeExpr` is the macro root type (e.g. `"Blog"`).
    /// For `index > 0`: `rootTypeExpr` is `"_H{index-1}.Value"` — the associated-type chain.
    // swiftlint:disable:next function_body_length
    init(dependentHopStruct index: Int, rootTypeExpr: String, prop: String, writable: Bool = false) {
        // Build the key-path literal: \{rootTypeExpr}.{prop}
        // rootTypeExpr may be dotted (e.g. "_H0.Value") — TypeSyntax(dottedName:) handles that.
        let keyPathLiteral = ExprSyntax(KeyPathExprSyntax(
            root: TypeSyntax(dottedName: rootTypeExpr),
            components: KeyPathComponentListSyntax([
                KeyPathComponentSyntax(
                    period: .periodToken(),
                    component: .property(KeyPathPropertyComponentSyntax(
                        declName: DeclReferenceExprSyntax(baseName: .identifier(prop))
                    ))
                ),
            ])
        ))

        // Build: KeyPath<{rootTypeExpr}, _>  or  WritableKeyPath<{rootTypeExpr}, _>
        // GenericArgumentSyntax.Argument.type(_) is required; passing TypeSyntax directly is deprecated.
        // IdentifierTypeSyntax(name: .wildcardToken()) represents the `_` wildcard type.
        // TypeSyntax(dottedName:) handles both simple ("Blog") and dotted ("_H0.Value") names.
        let wildcardType = TypeSyntax(IdentifierTypeSyntax(name: .wildcardToken()))
        let keyPathTypeName = writable ? "WritableKeyPath" : "KeyPath"
        let keyPathGenericType = TypeSyntax(IdentifierTypeSyntax(
            name: .identifier(keyPathTypeName),
            genericArgumentClause: GenericArgumentClauseSyntax(
                arguments: GenericArgumentListSyntax([
                    GenericArgumentSyntax(
                        argument: .type(TypeSyntax(dottedName: rootTypeExpr)),
                        trailingComma: .commaToken(trailingTrivia: .space)
                    ),
                    GenericArgumentSyntax(argument: .type(wildcardType)),
                ])
            )
        ))

        // Build: nonisolated(unsafe) static let value: KeyPath<...> = \...
        let letDecl = VariableDeclSyntax(
            modifiers: DeclModifierListSyntax([
                DeclModifierSyntax(
                    name: .keyword(.nonisolated),
                    detail: DeclModifierDetailSyntax(
                        leftParen: .leftParenToken(),
                        detail: .keyword(.unsafe),
                        rightParen: .rightParenToken(trailingTrivia: .space)
                    )
                ),
                DeclModifierSyntax(name: .keyword(.static, trailingTrivia: .space)),
            ]),
            bindingSpecifier: .keyword(.let, trailingTrivia: .space),
            bindings: PatternBindingListSyntax([
                PatternBindingSyntax(
                    pattern: PatternSyntax(IdentifierPatternSyntax(identifier: .identifier("value"))),
                    typeAnnotation: TypeAnnotationSyntax(
                        colon: .colonToken(trailingTrivia: .space),
                        type: keyPathGenericType
                    ),
                    initializer: InitializerClauseSyntax(
                        equal: .equalToken(leadingTrivia: .space, trailingTrivia: .space),
                        value: keyPathLiteral
                    )
                ),
            ])
        )

        // Build: @unchecked Sendable
        // Use the non-deprecated AttributedTypeSyntax init (specifiers:attributes:baseType:).
        let uncheckedAttr = AttributeSyntax(
            atSign: .atSignToken(),
            attributeName: TypeSyntax(IdentifierTypeSyntax(name: .identifier("unchecked")))
        )
        let uncheckedSendableType = TypeSyntax(AttributedTypeSyntax(
            specifiers: TypeSpecifierListSyntax([]),
            attributes: AttributeListSyntax([.attribute(uncheckedAttr)]),
            baseType: IdentifierTypeSyntax(name: .identifier("Sendable"))
        ))

        // Conformance list: DependentHop (or DependentWritableHop), @unchecked Sendable
        let dependentHopName = writable ? "DependentWritableHop" : "DependentHop"
        let inheritanceClause = InheritanceClauseSyntax(
            colon: .colonToken(trailingTrivia: .space),
            inheritedTypes: InheritedTypeListSyntax([
                InheritedTypeSyntax(
                    type: TypeSyntax(IdentifierTypeSyntax(name: .identifier(dependentHopName))),
                    trailingComma: .commaToken(trailingTrivia: .space)
                ),
                InheritedTypeSyntax(type: uncheckedSendableType),
            ])
        )

        let structDecl = StructDeclSyntax(
            name: .identifier("_H\(index)", trailingTrivia: .space),
            inheritanceClause: inheritanceClause,
            memberBlock: MemberBlockSyntax(
                leftBrace: .leftBraceToken(trailingTrivia: .newline),
                members: MemberBlockItemListSyntax([
                    MemberBlockItemSyntax(decl: DeclSyntax(letDecl)),
                ]),
                rightBrace: .rightBraceToken(leadingTrivia: .newline)
            )
        )
        self = DeclSyntax(structDecl)
    }
}

extension ExprSyntax {
    /// `PathHopID({Root}.{Cap(prop)}Hop.self)` — hop ID for the first hop (i=0).
    init(firstHopID root: String, prop: String) {
        let hopTypeName = "\(root).\(prop.upperCamelCased)Hop"
        self = ExprSyntax(hopIDExpr: hopTypeName)
    }

    /// `PathHopID(_H{prevIndex}.Value.{Cap(prop)}Hop.self)` — hop ID for i>0 hops.
    init(chainedHopID prevIndex: Int, prop: String) {
        let hopTypeName = "_H\(prevIndex).Value.\(prop.upperCamelCased)Hop"
        self = ExprSyntax(hopIDExpr: hopTypeName)
    }

    /// `_H{index}.value` — the step expression for use in IIFE Leaf/Branch `step:` arguments.
    init(hopStep index: Int) {
        let base = ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier("_H\(index)")))
        self = ExprSyntax(MemberAccessExprSyntax(
            base: base,
            period: .periodToken(),
            name: .identifier("value")
        ))
    }
}
