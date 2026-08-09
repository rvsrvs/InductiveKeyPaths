import SwiftSyntax

// MARK: - LensAttachmentValidationInput

/// Input to the L1 (AttachmentValidation) pass for `@Lens`.
///
/// Carries the attribute node and the declaration the attribute is attached to.
/// The pass verifies the attached declaration is a `struct`; non-structs produce
/// a `GADTPassError` rather than a diagnostic, so unit tests can assert the failure
/// without a macro expansion context.
public struct LensAttachmentValidationInput: GADTPassInput {
    /// The `@Lens(...)` attribute node.
    public let attribute: AttributeSyntax
    /// The declaration the attribute is attached to.
    public let declaration: DeclGroupSyntax

    public init(attribute: AttributeSyntax, declaration: DeclGroupSyntax) {
        self.attribute = attribute
        self.declaration = declaration
    }
}

// MARK: - LensAttachmentValidationOutput

/// Output of the L1 pass.
///
/// Wraps the validated `StructDeclSyntax` so downstream passes receive a
/// statically-typed struct declaration without re-checking the kind.
public struct LensAttachmentValidationOutput: GADTPassOutput {
    /// The validated struct declaration.
    public let structDecl: StructDeclSyntax

    public init(structDecl: StructDeclSyntax) {
        self.structDecl = structDecl
    }
}

// MARK: - LensAttachmentValidationPass

/// L1 — verifies `@Lens` is attached to a `struct`.
///
/// Throws `GADTPassError.wrongAttachmentKind` for any non-struct target.
/// The caller (typically `LensAttachedMacro`) emits the corresponding
/// diagnostic using the error's `description` field.
public struct LensAttachmentValidationPass: GADTPass {
    public typealias Input = LensAttachmentValidationInput
    public typealias Output = LensAttachmentValidationOutput

    public init() {}

    public func run(_ input: borrowing LensAttachmentValidationInput) throws(GADTPassError) -> LensAttachmentValidationOutput {
        guard let structDecl = input.declaration.as(StructDeclSyntax.self) else {
            throw GADTPassError.wrongAttachmentKind(
                pass: "LensAttachmentValidationPass",
                detail: "@Lens can only be applied to a struct"
            )
        }
        return LensAttachmentValidationOutput(structDecl: structDecl)
    }
}
