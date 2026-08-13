// swiftlint:disable file_length
// Rationale: §4.4.7 requires all SwiftSyntax-returning helpers to live as extension initializers
// on their return type. The IIFE builder family (read-only + writable) and all sub-expression
// builders for `DeclSyntax`, `ExprSyntax` hop-self-ref, and spine expressions naturally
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
    ///     return Namespace.branch(_H0.self, tail: Namespace.leaf(_H1.self))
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
    /// is preserved because `WritableKeyPath` IS-A `KeyPath` and Swift interns key path literals per
    /// property — the same underlying object is returned regardless of which family stores the path.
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
        let statements = CodeBlockItemListSyntax.iifeBody(
            root: root,
            components: components,
            namespace: namespace,
            writable: writable
        )
        let closure = ClosureExprSyntax(
            leftBrace: .leftBraceToken(trailingTrivia: .newline),
            statements: statements,
            rightBrace: .rightBraceToken(leadingTrivia: .newline)
        )
        self = ExprSyntax(FunctionCallExprSyntax(
            calledExpression: ExprSyntax(closure),
            leftParen: .leftParenToken(),
            arguments: LabeledExprListSyntax([]),
            rightParen: .rightParenToken()
        ))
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
        let drained = Self.drainUppercasePrefix(root: root, from: components)
        var names: [String] = drained.consumed ? ["SelfHop"] : []
        names.append(contentsOf: drained.props.map { "\($0.upperCamelCased)Hop" })
        return names
    }

    private static func drainUppercasePrefix(
        root: String?,
        from components: [String]
    ) -> (consumed: Bool, props: [String]) {
        guard root != nil else { return (false, components) }
        var idx = 0
        while idx < components.count, components[idx].first?.isUppercase == true {
            idx += 1
        }
        return idx > 0 ? (true, Array(components[idx...])) : (false, components)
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
        self = ExprSyntax(
            namespaceCall: namespace,
            name: "Leaf",
            arguments: [
                LabeledExprSyntax(step: anchor, trailingComma: true),
                LabeledExprSyntax(hopIDLabel: hopTypeName, trailingComma: false),
            ]
        )
    }

    /// <namespace>.Branch(step: <head>, hopID: PathHopID(<headHopTypeName>.self), tail: <tail>)
    init(inductiveKeyPathBranch head: ExprSyntax, headHopTypeName: String, tail: ExprSyntax, namespace: String) {
        self = ExprSyntax(
            namespaceCall: namespace,
            name: "Branch",
            arguments: [
                LabeledExprSyntax(step: head, trailingComma: true),
                LabeledExprSyntax(hopIDLabel: headHopTypeName, trailingComma: true),
                LabeledExprSyntax(tailLabel: tail),
            ]
        )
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

    /// Internal: recursively builds the nested `Leaf`/`Branch` spine for the IIFE form.
    ///
    /// Emits `Namespace.Leaf(_H{index}.self)` and
    /// `Namespace.Branch(_H{index}.self, tail: …)`, delegating to the
    /// `DependentHop` factory overloads on the namespace so the macro site carries no explicit
    /// `step:`/`hopID:` arguments.
    init(inductiveIIFESpine components: [String], namespace: String, index: Int) {
        precondition(!components.isEmpty)
        let hopRef = ExprSyntax(hopSelfRef: index)
        if components.count == 1 {
            self = ExprSyntax(namespaceCall: namespace, name: "leaf", arguments: [LabeledExprSyntax(expression: hopRef)])
            return
        }
        let tail = ExprSyntax(
            inductiveIIFESpine: Array(components.dropFirst()),
            namespace: namespace,
            index: index + 1
        )
        self = ExprSyntax(
            namespaceCall: namespace,
            name: "branch",
            arguments: [
                LabeledExprSyntax(expression: hopRef, trailingComma: .commaToken(trailingTrivia: .spaces(1))),
                LabeledExprSyntax(tailLabel: tail),
            ]
        )
    }

    fileprivate init(namespaceCall namespace: String, name: String, arguments: [LabeledExprSyntax]) {
        self = ExprSyntax(FunctionCallExprSyntax(
            calledExpression: ExprSyntax(MemberAccessExprSyntax(
                base: ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier(namespace))),
                period: .periodToken(),
                name: .identifier(name)
            )),
            leftParen: .leftParenToken(),
            arguments: LabeledExprListSyntax(arguments),
            rightParen: .rightParenToken()
        ))
    }
}

private extension CodeBlockItemListSyntax {
    static func iifeBody(
        root: String,
        components: [String],
        namespace: String,
        writable: Bool
    ) -> CodeBlockItemListSyntax {
        var items = components.enumerated().map { index, prop -> CodeBlockItemSyntax in
            let rootTypeExpr = index == 0 ? root : "_H\(index - 1).Value"
            let decl = DeclSyntax(
                dependentHopStruct: index, rootTypeExpr: rootTypeExpr, prop: prop, writable: writable
            )
            return CodeBlockItemSyntax(item: .decl(decl))
        }
        items.append(CodeBlockItemSyntax(
            item: .stmt(StmtSyntax(ReturnStmtSyntax(
                returnKeyword: .keyword(.return, trailingTrivia: .space),
                expression: ExprSyntax(inductiveIIFESpine: components, namespace: namespace, index: 0)
            )))
        ))
        return CodeBlockItemListSyntax(items)
    }
}

extension LabeledExprSyntax {
    init(step expression: ExprSyntax, trailingComma: Bool) {
        self.init(
            label: .identifier("step"),
            colon: .colonToken(trailingTrivia: .spaces(1)),
            expression: expression,
            trailingComma: trailingComma ? .commaToken(trailingTrivia: .spaces(1)) : nil
        )
    }

    init(hopIDLabel typeName: String, trailingComma: Bool) {
        self.init(
            label: .identifier("hopID"),
            colon: .colonToken(trailingTrivia: .spaces(1)),
            expression: ExprSyntax(hopIDExpr: typeName),
            trailingComma: trailingComma ? .commaToken(trailingTrivia: .spaces(1)) : nil
        )
    }

    init(tailLabel expression: ExprSyntax) {
        self.init(
            label: .identifier("tail"),
            colon: .colonToken(trailingTrivia: .spaces(1)),
            expression: expression
        )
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
    /// Both variants satisfy `DependentHop.hopID` via the protocol default (`PathHopID(value)`),
    /// so cross-family `isSuperpath` comparisons remain valid.
    ///
    /// For `index == 0`: `rootTypeExpr` is the macro root type (e.g. `"Blog"`).
    /// For `index > 0`: `rootTypeExpr` is `"_H{index-1}.Value"` — the associated-type chain.
    init(dependentHopStruct index: Int, rootTypeExpr: String, prop: String, writable: Bool = false) {
        let valueDecl = VariableDeclSyntax(
            dependentHopValue: ExprSyntax(absoluteKeyPath: rootTypeExpr, component: prop),
            keyPathType: TypeSyntax(keyPathGeneric: rootTypeExpr, writable: writable)
        )
        let structDecl = StructDeclSyntax(
            name: .identifier("_H\(index)", trailingTrivia: .space),
            inheritanceClause: InheritanceClauseSyntax(dependentHop: writable),
            memberBlock: MemberBlockSyntax(
                leftBrace: .leftBraceToken(trailingTrivia: .newline),
                members: MemberBlockItemListSyntax([
                    MemberBlockItemSyntax(decl: DeclSyntax(valueDecl)),
                ]),
                rightBrace: .rightBraceToken(leadingTrivia: .newline)
            )
        )
        self = DeclSyntax(structDecl)
    }
}

private extension TypeSyntax {
    init(keyPathGeneric rootTypeExpr: String, writable: Bool) {
        let wildcardType = TypeSyntax(IdentifierTypeSyntax(name: .wildcardToken()))
        self.init(IdentifierTypeSyntax(
            name: .identifier(writable ? "WritableKeyPath" : "KeyPath"),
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
    }
}

private extension InheritanceClauseSyntax {
    init(dependentHop writable: Bool) {
        let hopName = writable ? "DependentWritableHop" : "DependentHop"
        let uncheckedAttr = AttributeSyntax(
            atSign: .atSignToken(),
            attributeName: TypeSyntax(IdentifierTypeSyntax(name: .identifier("unchecked")))
        )
        let uncheckedSendable = TypeSyntax(AttributedTypeSyntax(
            specifiers: TypeSpecifierListSyntax([]),
            attributes: AttributeListSyntax([.attribute(uncheckedAttr)]),
            baseType: IdentifierTypeSyntax(name: .identifier("Sendable"))
        ))
        self.init(
            colon: .colonToken(trailingTrivia: .space),
            inheritedTypes: InheritedTypeListSyntax([
                InheritedTypeSyntax(
                    type: TypeSyntax(IdentifierTypeSyntax(name: .identifier(hopName))),
                    trailingComma: .commaToken(trailingTrivia: .space)
                ),
                InheritedTypeSyntax(type: uncheckedSendable),
            ])
        )
    }
}

private extension VariableDeclSyntax {
    init(dependentHopValue value: ExprSyntax, keyPathType: TypeSyntax) {
        self.init(
            modifiers: .nonisolatedUnsafeStatic,
            bindingSpecifier: .keyword(.let, trailingTrivia: .space),
            bindings: PatternBindingListSyntax([
                PatternBindingSyntax(
                    pattern: PatternSyntax(IdentifierPatternSyntax(identifier: .identifier("value"))),
                    typeAnnotation: TypeAnnotationSyntax(
                        colon: .colonToken(trailingTrivia: .space),
                        type: keyPathType
                    ),
                    initializer: InitializerClauseSyntax(
                        equal: .equalToken(leadingTrivia: .space, trailingTrivia: .space),
                        value: value
                    )
                ),
            ])
        )
    }
}

private extension DeclModifierListSyntax {
    static var nonisolatedUnsafeStatic: DeclModifierListSyntax {
        DeclModifierListSyntax([
            DeclModifierSyntax(
                name: .keyword(.nonisolated),
                detail: DeclModifierDetailSyntax(
                    leftParen: .leftParenToken(),
                    detail: .keyword(.unsafe),
                    rightParen: .rightParenToken(trailingTrivia: .space)
                )
            ),
            DeclModifierSyntax(name: .keyword(.static, trailingTrivia: .space)),
        ])
    }
}

extension ExprSyntax {
    /// `_H{index}.self` — the hop struct metatype for use in IIFE `Leaf`/`Branch` factory calls.
    ///
    /// Passing `_H{index}.self` to the `DependentHop` factory overloads (`Leaf(_:)`,
    /// `Branch(_:tail:)`) lets the compiler specialize the generic at compile time — `H.value` and
    /// `H.hopID` are resolved as direct static property accesses with no runtime overhead.
    init(hopSelfRef index: Int) {
        let base = ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier("_H\(index)")))
        self = ExprSyntax(MemberAccessExprSyntax(
            base: base,
            period: .periodToken(),
            name: .identifier("self")
        ))
    }
}
