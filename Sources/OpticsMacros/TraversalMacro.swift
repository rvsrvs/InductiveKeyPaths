import GADTMacroPasses
import InductiveKeyPathSyntax
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

// MARK: - TraversalAttachedDiagnostic

enum TraversalAttachedDiagnostic: DiagnosticMessage {
    case requiresArrayType
    case requiresStructAttachment
    case missingEnclosingType

    var message: String {
        switch self {
            case .requiresArrayType:
                "@Traversal requires a property of type [Element] or Array<Element>"
            case .requiresStructAttachment:
                "@Traversal can only be applied to a stored property in a struct"
            case .missingEnclosingType:
                "@Traversal cannot determine the enclosing type — attach to a named struct"
        }
    }

    var diagnosticID: MessageID {
        switch self {
            case .requiresArrayType:
                MessageID(domain: "TraversalMacro", id: "requiresArrayType")
            case .requiresStructAttachment:
                MessageID(domain: "TraversalMacro", id: "requiresStructAttachment")
            case .missingEnclosingType:
                MessageID(domain: "TraversalMacro", id: "missingEnclosingType")
        }
    }

    var severity: DiagnosticSeverity {
        .error
    }
}

enum InductiveTraversalMacroDiagnostic: DiagnosticMessage {
    case requiresSingleHop

    var message: String {
        switch self {
            case .requiresSingleHop:
                "#inductiveTraversal requires a single-hop key path (\\Root.property); " +
                    "multi-hop traversals must be composed manually using InductiveTraversal.Branch"
        }
    }

    var diagnosticID: MessageID {
        switch self {
            case .requiresSingleHop:
                MessageID(domain: "InductiveTraversalMacro", id: "requiresSingleHop")
        }
    }

    var severity: DiagnosticSeverity {
        .error
    }
}

// MARK: - TraversalMacro

/// Backs the `@Traversal` property annotation — the fan-out optic peer generator.
///
/// Applied to a stored `var` property of type `[Element]` (or `Array<Element>`), it generates
/// two peer declarations at the same scope (as members of the enclosing struct):
///
/// - `public enum {PropertyName}Hop {}` — a zero-byte hop-token type for cross-family identity.
/// - `public struct {PropertyName}Path: DependentTypes { public static let value = … }` —
///   a `DependentTypes`-conforming type whose `value` is an
///   `InductiveTraversal.Leaf<Root, Element>` anchored at `\Root.propertyName`.
///
/// The root type is extracted from the enclosing struct's name via `context.lexicalContext`.
public struct TraversalMacro: PeerMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) -> [DeclSyntax] {
        // T1 — validate attachment to a variable declaration
        guard let parsed = TraversalPeerBinding(declaration: declaration, context: context) else {
            diagnosePeerFailure(declaration: declaration, node: node, context: context)
            return []
        }
        let propertyName = parsed.propertyName
        let rootTypeName = parsed.rootTypeName

        // T5 / T6 — emit hop token + DependentTypes path struct
        let hopDecl = EnumDeclSyntax(traversalHop: propertyName)
        let pathStruct = StructDeclSyntax(traversalPath: propertyName, rootTypeName: rootTypeName)
        return [DeclSyntax(hopDecl), DeclSyntax(pathStruct)]
    }

    private static func diagnosePeerFailure(
        declaration: some DeclSyntaxProtocol,
        node: AttributeSyntax,
        context: some MacroExpansionContext
    ) {
        if let varDecl = declaration.as(VariableDeclSyntax.self),
           let binding = varDecl.bindings.first,
           binding.pattern.is(IdentifierPatternSyntax.self)
        {
            if binding.typeAnnotation?.type.arrayElementTypeName == nil {
                context.diagnose(Diagnostic(node: node, message: TraversalAttachedDiagnostic.requiresArrayType))
                return
            }
            if context.lexicalContext.compactMap({ $0.as(StructDeclSyntax.self) }).first == nil {
                context.diagnose(Diagnostic(node: node, message: TraversalAttachedDiagnostic.missingEnclosingType))
                return
            }
        }
        context.diagnose(Diagnostic(node: node, message: TraversalAttachedDiagnostic.requiresStructAttachment))
    }
}

private struct TraversalPeerBinding {
    let propertyName: String
    let rootTypeName: String

    init?(declaration: some DeclSyntaxProtocol, context: some MacroExpansionContext) {
        guard let varDecl = declaration.as(VariableDeclSyntax.self),
              let binding = varDecl.bindings.first,
              let pattern = binding.pattern.as(IdentifierPatternSyntax.self),
              binding.typeAnnotation?.type.arrayElementTypeName != nil,
              let enclosing = context.lexicalContext.compactMap({ $0.as(StructDeclSyntax.self) }).first else
        {
            return nil
        }
        self.propertyName = pattern.identifier.text
        self.rootTypeName = enclosing.name.text
    }
}

// MARK: - EnumDeclSyntax traversal hop initializer

extension EnumDeclSyntax {
    /// `public enum {PropertyName}Hop {}` — zero-byte hop-token type.
    init(traversalHop propertyName: String) {
        self = EnumDeclSyntax(
            modifiers: DeclModifierListSyntax([DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space))]),
            name: .identifier("\(propertyName.upperCamelCased)Hop"),
            memberBlock: MemberBlockSyntax(members: MemberBlockItemListSyntax([]))
        )
    }
}

// MARK: - StructDeclSyntax traversal path initializer

extension StructDeclSyntax {
    /// `public struct {PropertyName}Path: DependentTypes { public static let value = … }`
    init(traversalPath propertyName: String, rootTypeName: String) {
        let leafExpr = ExprSyntax(
            inductiveTraversalLeaf: ExprSyntax(absoluteKeyPath: rootTypeName, component: propertyName)
        )
        self = StructDeclSyntax(
            modifiers: DeclModifierListSyntax([DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space))]),
            name: .identifier("\(propertyName.upperCamelCased)Path"),
            inheritanceClause: InheritanceClauseSyntax(
                colon: .colonToken(trailingTrivia: .space),
                inheritedTypes: InheritedTypeListSyntax([
                    InheritedTypeSyntax(type: TypeSyntax(IdentifierTypeSyntax(name: .identifier("DependentTypes")))),
                ])
            ),
            memberBlock: MemberBlockSyntax(members: MemberBlockItemListSyntax([
                MemberBlockItemSyntax(decl: DeclSyntax(VariableDeclSyntax(publicStaticValue: leafExpr))),
            ]))
        )
    }
}

private extension VariableDeclSyntax {
    init(publicStaticValue value: ExprSyntax) {
        self.init(
            modifiers: DeclModifierListSyntax([
                DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space)),
                DeclModifierSyntax(name: .keyword(.static, trailingTrivia: .space)),
            ]),
            bindingSpecifier: .keyword(.let, trailingTrivia: .space),
            bindings: PatternBindingListSyntax([
                PatternBindingSyntax(
                    pattern: IdentifierPatternSyntax(identifier: .identifier("value")),
                    initializer: InitializerClauseSyntax(
                        equal: .equalToken(leadingTrivia: .space, trailingTrivia: .space),
                        value: value
                    )
                ),
            ])
        )
    }
}

// MARK: - InductiveTraversalMacro

/// Backs the `#inductiveTraversal` freestanding term-former — the fan-out traversal parallel to
/// ``InductiveWritableMacro``. It emits an `InductiveTraversal.Leaf` constructor from a single-hop
/// `WritableKeyPath<Root, [Value]>` literal (D6). The term-former is distinctly named to follow
/// the same pattern as `#inductiveWritable`, keeping `#inductive` byte-for-byte unchanged.
public struct InductiveTraversalMacro: ExpressionMacro {
    public static func expansion(
        of node: some FreestandingMacroExpansionSyntax,
        in context: some MacroExpansionContext
    ) -> ExprSyntax {
        guard let parsed = InductiveMacro.parse(node: node, context: context) else {
            return ExprSyntax.fatalErrorPlaceholder
        }
        guard parsed.components.count == 1 else {
            context.diagnose(Diagnostic(node: node, message: InductiveTraversalMacroDiagnostic.requiresSingleHop))
            return ExprSyntax.fatalErrorPlaceholder
        }
        return ExprSyntax(
            inductiveTraversalLeaf: ExprSyntax(absoluteKeyPath: parsed.rootType, component: parsed.components[0])
        )
    }
}

// MARK: - TypeSyntax array-element extraction

private extension TypeSyntax {
    /// Extracts the element type from `[Element]` or `Array<Element>` type syntax.
    ///
    /// Returns `nil` if the type is not a recognized array sugar form.
    var arrayElementTypeName: String? {
        // Array sugar: [Element]
        if let arrayType = self.as(ArrayTypeSyntax.self) {
            return arrayType.element.trimmedDescription
        }
        // Generic form: Array<Element>
        if let identifierType = self.as(IdentifierTypeSyntax.self),
           identifierType.name.text == "Array",
           let genericArgs = identifierType.genericArgumentClause,
           genericArgs.arguments.count == 1,
           let firstArg = genericArgs.arguments.first
        {
            return firstArg.argument.trimmedDescription
        }
        return nil
    }
}

// MARK: - ExprSyntax helpers for InductiveTraversal.Leaf

extension ExprSyntax {
    /// `InductiveTraversal.Leaf(step: <keyPath>)` — the traversal leaf constructor.
    ///
    /// Unlike `InductiveWritableKeyPath.Leaf`, `InductiveTraversal.Leaf` does not take a `hopID:`
    /// argument — the hop-token infrastructure for traversal cross-family identity is separate
    /// (Phase 5). The macro emits only the `step:` parameter.
    init(inductiveTraversalLeaf keyPath: ExprSyntax) {
        self = ExprSyntax(FunctionCallExprSyntax(
            calledExpression: ExprSyntax(MemberAccessExprSyntax(
                base: ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier("InductiveTraversal"))),
                period: .periodToken(),
                name: .identifier("Leaf")
            )),
            leftParen: .leftParenToken(),
            arguments: LabeledExprListSyntax([
                LabeledExprSyntax(
                    label: .identifier("step"),
                    colon: .colonToken(trailingTrivia: .spaces(1)),
                    expression: keyPath
                ),
            ]),
            rightParen: .rightParenToken()
        ))
    }
}
