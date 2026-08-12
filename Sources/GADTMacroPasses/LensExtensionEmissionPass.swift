import SwiftSyntax

// MARK: - LensExtensionEmissionInput

/// Input to the L5 (ExtensionEmission) pass for `@Lens`.
///
/// Carries the type being extended (as `TypeSyntax` for concrete storage), the hop enum
/// declarations (from L3), and the GADT spine expression (from L4). The pass assembles
/// these into the final `extension Foo: DependentTypes { … }` declaration returned to the
/// macro host.
public struct LensExtensionEmissionInput: GADTPassInput {
    /// The type the `@Lens` attribute is attached to, used as the extended type.
    /// Stored as `TypeSyntax` (concrete) so the pass does not box a protocol existential.
    public let extendedType: TypeSyntax
    /// The hop enum declarations (output of the L3 pass).
    public let hopDecls: [EnumDeclSyntax]
    /// The GADT spine `ExprSyntax` (output of the L4 pass).
    public let valueExpr: ExprSyntax

    public init(extendedType: TypeSyntax, hopDecls: [EnumDeclSyntax], valueExpr: ExprSyntax) {
        self.extendedType = extendedType
        self.hopDecls = hopDecls
        self.valueExpr = valueExpr
    }
}

// MARK: - LensExtensionEmissionOutput

/// Output of the L5 pass.
///
/// A single `extension <Type>: DependentTypes { … }` declaration ready to be
/// returned from `LensAttachedMacro.expansion(of:attachedTo:providingExtensionsOf:…)`.
public struct LensExtensionEmissionOutput: GADTPassOutput {
    /// The assembled extension declaration.
    public let extensionDecl: ExtensionDeclSyntax

    public init(extensionDecl: ExtensionDeclSyntax) {
        self.extensionDecl = extensionDecl
    }
}

// MARK: - LensExtensionEmissionPass

/// L5 — assembles the `extension Foo: DependentTypes { … }` declaration.
///
/// Takes the hop enum decls and the `value` binding expression and emits a single
/// `ExtensionDeclSyntax` conforming to `DependentTypes`, with the hop enums and
/// the `public static let value = …` binding as members.
public struct LensExtensionEmissionPass: GADTPass {
    public typealias Input = LensExtensionEmissionInput
    public typealias Output = LensExtensionEmissionOutput

    public init() {}

    public func run(_ input: borrowing LensExtensionEmissionInput) throws(GADTPassError) -> LensExtensionEmissionOutput {
        LensExtensionEmissionOutput(
            extensionDecl: ExtensionDeclSyntax(lensDependentTypes: input)
        )
    }
}

private extension ExtensionDeclSyntax {
    init(lensDependentTypes input: borrowing LensExtensionEmissionInput) {
        let valueItem = MemberBlockItemSyntax(decl: DeclSyntax(VariableDeclSyntax(lensStaticValue: input.valueExpr)))
        let hopItems = input.hopDecls.map { MemberBlockItemSyntax(decl: DeclSyntax($0)) }
        self.init(
            extensionKeyword: .keyword(.extension, trailingTrivia: .space),
            extendedType: input.extendedType.trimmed,
            inheritanceClause: InheritanceClauseSyntax(
                colon: .colonToken(trailingTrivia: .space),
                inheritedTypes: InheritedTypeListSyntax([
                    InheritedTypeSyntax(type: TypeSyntax(IdentifierTypeSyntax(name: .identifier("DependentTypes")))),
                ])
            ),
            memberBlock: MemberBlockSyntax(members: MemberBlockItemListSyntax(hopItems + [valueItem]))
        )
    }
}

private extension VariableDeclSyntax {
    init(lensStaticValue valueExpr: ExprSyntax) {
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
                        value: valueExpr
                    )
                ),
            ])
        )
    }
}
