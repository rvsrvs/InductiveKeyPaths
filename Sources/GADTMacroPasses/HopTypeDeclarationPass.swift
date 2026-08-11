import InductiveKeyPathSyntax
import SwiftSyntax

// MARK: - HopTypeDeclarationInput

/// Input to the L3 (HopTypeDeclaration) pass.
///
/// Carries the root type string and the ordered list of key-path components.
/// The pass generates a `public enum XxxHop {}` declaration for every hop the
/// `InductiveKeyPath` / `InductiveWritableKeyPath` GADT spine references.
public struct HopTypeDeclarationInput: GADTPassInput {
    /// Root type name (e.g. `"Company"`). May be `nil` for relative paths; the
    /// hop names are derived solely from `components`.
    public let rootType: String?
    /// Ordered key-path property components (e.g. `["division", "region"]`).
    public let components: [String]

    public init(rootType: String?, components: [String]) {
        self.rootType = rootType
        self.components = components
    }
}

// MARK: - HopTypeDeclarationOutput

/// Output of the L3 pass.
///
/// An ordered list of empty `public enum XxxHop {}` declarations ready to be
/// inserted as `MemberBlockItemSyntax` elements inside the emitted extension.
public struct HopTypeDeclarationOutput: GADTPassOutput {
    /// The hop enum declarations, in the order they appear in the expansion.
    public let hopDecls: [EnumDeclSyntax]
    /// The hop type names (e.g. `["DivisionHop", "RegionHop"]`), parallel to `hopDecls`.
    public let hopTypeNames: [String]

    public init(hopDecls: [EnumDeclSyntax], hopTypeNames: [String]) {
        self.hopDecls = hopDecls
        self.hopTypeNames = hopTypeNames
    }
}

// MARK: - HopTypeDeclarationPass

/// L3 — generates `public enum XxxHop {}` declarations for each key-path hop.
///
/// The pass computes hop names via the same rule as
/// `ExprSyntax.attachedMacroHopTypeNames(root:components:)` and emits a corresponding empty
/// enum for each name. A `"SelfHop"` entry is inserted when an uppercase-prefix
/// drain introduces an identity hop.
public struct HopTypeDeclarationPass: GADTPass {
    public typealias Input = HopTypeDeclarationInput
    public typealias Output = HopTypeDeclarationOutput

    public init() {}

    public func run(_ input: borrowing HopTypeDeclarationInput) throws(GADTPassError) -> HopTypeDeclarationOutput {
        guard !input.components.isEmpty else {
            throw GADTPassError.unexpectedShape(
                pass: "HopTypeDeclarationPass",
                detail: "components must be non-empty"
            )
        }
        let names = ExprSyntax.attachedMacroHopTypeNames(root: input.rootType, components: input.components)
        let decls = names.map { name in
            EnumDeclSyntax(
                modifiers: DeclModifierListSyntax([
                    DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space)),
                ]),
                name: .identifier(name),
                memberBlock: MemberBlockSyntax(members: MemberBlockItemListSyntax([]))
            )
        }
        return HopTypeDeclarationOutput(hopDecls: decls, hopTypeNames: names)
    }
}
