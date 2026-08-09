import InductiveCasePathSyntax
import InductiveKeyPathSyntax
import SwiftSyntax

// MARK: - P1: PrismAttachmentValidationPass

/// Input to the P1 (AttachmentValidation) pass for `@Prism`.
///
/// Carries the attribute node and the declaration the attribute is attached to.
/// The pass verifies the attached declaration is an `enum`; non-enums produce
/// a `GADTPassError` rather than a diagnostic, so unit tests can assert the failure
/// without a macro expansion context.
public struct PrismAttachmentValidationInput: GADTPassInput {
    /// The `@Prism` attribute node.
    public let attribute: AttributeSyntax
    /// The declaration the attribute is attached to.
    public let declaration: DeclGroupSyntax

    public init(attribute: AttributeSyntax, declaration: DeclGroupSyntax) {
        self.attribute = attribute
        self.declaration = declaration
    }
}

/// Output of the P1 pass.
///
/// Wraps the validated `EnumDeclSyntax` so downstream passes receive a
/// statically-typed enum declaration without re-checking the kind.
public struct PrismAttachmentValidationOutput: GADTPassOutput {
    /// The validated enum declaration.
    public let enumDecl: EnumDeclSyntax

    public init(enumDecl: EnumDeclSyntax) {
        self.enumDecl = enumDecl
    }
}

/// P1 — verifies `@Prism` is attached to an `enum`.
///
/// Throws `GADTPassError.wrongAttachmentKind` for any non-enum target.
/// The caller (typically `PrismAttachedMacro`) emits the corresponding
/// diagnostic using the error's `description` field.
public struct PrismAttachmentValidationPass: GADTPass {
    public typealias Input = PrismAttachmentValidationInput
    public typealias Output = PrismAttachmentValidationOutput

    public init() {}

    public func run(
        _ input: borrowing PrismAttachmentValidationInput
    ) throws(GADTPassError) -> PrismAttachmentValidationOutput {
        guard let enumDecl = input.declaration.as(EnumDeclSyntax.self) else {
            throw GADTPassError.wrongAttachmentKind(
                pass: "PrismAttachmentValidationPass",
                detail: "@Prism can only be applied to an enum"
            )
        }
        return PrismAttachmentValidationOutput(enumDecl: enumDecl)
    }
}

// MARK: - P2: PrismCaseCollectionPass

/// Input to the P2 (CaseCollection) pass for `@Prism`.
///
/// Carries the enum declaration from which case information is extracted.
public struct PrismCaseCollectionInput: GADTPassInput {
    /// The `enum` declaration to collect cases from.
    public let enumDecl: EnumDeclSyntax

    public init(enumDecl: EnumDeclSyntax) {
        self.enumDecl = enumDecl
    }
}

/// Output of the P2 pass.
///
/// Carries the ordered list of `CaseInfo` values extracted from the enum's
/// `case` declarations. Each `CaseInfo` holds the case name, value type, and
/// parameter count needed by downstream passes (P3–P6).
public struct PrismCaseCollectionOutput: GADTPassOutput {
    /// Ordered `CaseInfo` values for every case element in the enum.
    public let cases: [CaseInfo]

    public init(cases: [CaseInfo]) {
        self.cases = cases
    }
}

/// P2 — collects `CaseInfo` for every case element in the attached enum.
///
/// For a case with zero associated values the value type is `"Void"`.
/// For a single associated value the value type is the parameter type description.
/// For two or more associated values the value type is a tuple description, e.g.
/// `"(String, Int)"`.
///
/// - Note: This pass never throws in practice — `GADTPass` requires `throws(GADTPassError)`
///   for protocol uniformity, but all non-case members are silently skipped rather than
///   rejected. The `try` at call sites is required by the protocol but the catch is unreachable.
public struct PrismCaseCollectionPass: GADTPass {
    public typealias Input = PrismCaseCollectionInput
    public typealias Output = PrismCaseCollectionOutput

    public init() {}

    public func run(
        _ input: borrowing PrismCaseCollectionInput
    ) throws(GADTPassError) -> PrismCaseCollectionOutput {
        var result: [CaseInfo] = []
        for member in input.enumDecl.memberBlock.members {
            guard let caseDecl = member.decl.as(EnumCaseDeclSyntax.self) else { continue }
            for element in caseDecl.elements {
                let name = element.name.text
                let params: [EnumCaseParameterSyntax] = element.parameterClause
                    .map { Array($0.parameters) } ?? []
                let paramCount = params.count
                let valueType: String = switch paramCount {
                    case 0:
                        "Void"
                    case 1:
                        params[0].type.trimmedDescription
                    default:
                        "(" + params.map(\.type.trimmedDescription).joined(separator: ", ") + ")"
                }
                result.append(CaseInfo(name: name, valueType: valueType, paramCount: paramCount))
            }
        }
        return PrismCaseCollectionOutput(cases: result)
    }
}

// MARK: - P3: PrismCasePathableExtensionEmissionPass

/// Input to the P3 (CasePathableExtensionEmission) pass for `@Prism`.
///
/// Carries the cases and the type being extended.
public struct PrismCasePathableExtensionEmissionInput: GADTPassInput {
    /// The ordered case list from P2.
    public let cases: [CaseInfo]
    /// The type syntax of the annotated enum.
    public let extendedType: TypeSyntax

    public init(cases: [CaseInfo], extendedType: TypeSyntax) {
        self.cases = cases
        self.extendedType = extendedType
    }
}

/// Output of the P3 pass.
///
/// A single `extension TypeName: CasePathable { … }` declaration ready to be
/// returned from the `ExtensionMacro` expansion.
public struct PrismCasePathableExtensionEmissionOutput: GADTPassOutput {
    /// The assembled `CasePathable` extension declaration.
    public let extensionDecl: ExtensionDeclSyntax

    public init(extensionDecl: ExtensionDeclSyntax) {
        self.extensionDecl = extensionDecl
    }
}

/// P3 — emits the `extension TypeName: CasePathable { … }` declaration.
///
/// Delegates to `ExtensionDeclSyntax(casePathable:conformingTo:)` from
/// `InductiveCasePathSyntax`.
public struct PrismCasePathableExtensionEmissionPass: GADTPass {
    public typealias Input = PrismCasePathableExtensionEmissionInput
    public typealias Output = PrismCasePathableExtensionEmissionOutput

    public init() {}

    public func run(
        _ input: borrowing PrismCasePathableExtensionEmissionInput
    ) throws(GADTPassError) -> PrismCasePathableExtensionEmissionOutput {
        do {
            let extensionDecl = try ExtensionDeclSyntax(
                casePathable: input.cases,
                conformingTo: input.extendedType
            )
            return PrismCasePathableExtensionEmissionOutput(extensionDecl: extensionDecl)
        } catch {
            throw GADTPassError.unexpectedShape(
                pass: "PrismCasePathableExtensionEmissionPass",
                detail: "CasePathable extension emission failed: \(error)"
            )
        }
    }
}

// MARK: - P4: PrismHopEnumEmissionPass

/// Input to the P4 (HopEnumEmission) pass for `@Prism`.
///
/// Carries a single `CaseInfo` value; the pass emits one `public enum {CaseName}Hop {}`
/// zero-byte token type for it.
public struct PrismHopEnumEmissionInput: GADTPassInput {
    /// The case to emit a hop-token enum for.
    public let caseInfo: CaseInfo

    public init(caseInfo: CaseInfo) {
        self.caseInfo = caseInfo
    }
}

/// Output of the P4 pass.
///
/// A single `public enum {CaseName}Hop {}` declaration.
public struct PrismHopEnumEmissionOutput: GADTPassOutput {
    /// The zero-byte hop-token enum declaration.
    public let hopDecl: EnumDeclSyntax

    public init(hopDecl: EnumDeclSyntax) {
        self.hopDecl = hopDecl
    }
}

/// P4 — emits the `public enum {CaseName}Hop {}` zero-byte token type for one enum case.
///
/// Hop tokens are used as `hopID:` discriminants in `InductiveCasePath.Leaf` and
/// `InductiveCasePath.Branch` initialisers. One token per case preserves the
/// zero-heap invariant (the token is a zero-byte type with no runtime representation).
public struct PrismHopEnumEmissionPass: GADTPass {
    public typealias Input = PrismHopEnumEmissionInput
    public typealias Output = PrismHopEnumEmissionOutput

    public init() {}

    public func run(
        _ input: borrowing PrismHopEnumEmissionInput
    ) throws(GADTPassError) -> PrismHopEnumEmissionOutput {
        let hopName = "\(input.caseInfo.name.upperCamelCased)Hop"
        let hopDecl = EnumDeclSyntax(
            modifiers: DeclModifierListSyntax([
                DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space)),
            ]),
            name: .identifier(hopName),
            memberBlock: MemberBlockSyntax(members: MemberBlockItemListSyntax([]))
        )
        return PrismHopEnumEmissionOutput(hopDecl: hopDecl)
    }
}

// MARK: - P5: PrismCasePathStructEmissionPass

/// Input to the P5 (CasePathStructEmission) pass for `@Prism`.
///
/// Carries a single `CaseInfo` value and the enclosing type name.
/// The pass emits a `public struct {CaseName}Path: DependentTypes { … }` declaration.
public struct PrismCasePathStructEmissionInput: GADTPassInput {
    /// The case to emit a path struct for.
    public let caseInfo: CaseInfo
    /// The name of the annotated enum (e.g. `"NetworkError"`).
    public let typeName: String

    public init(caseInfo: CaseInfo, typeName: String) {
        self.caseInfo = caseInfo
        self.typeName = typeName
    }
}

/// Output of the P5 pass.
///
/// A single `public struct {CaseName}Path: DependentTypes { public static let value = … }`
/// declaration.
public struct PrismCasePathStructEmissionOutput: GADTPassOutput {
    /// The path struct declaration.
    public let structDecl: StructDeclSyntax

    public init(structDecl: StructDeclSyntax) {
        self.structDecl = structDecl
    }
}

/// P5 — emits `public struct {CaseName}Path: DependentTypes { … }` for one enum case.
///
/// Delegates to `StructDeclSyntax(casePathStruct:typeName:)` from `InductiveCasePathSyntax`.
/// The `value` binding is an `InductiveCasePath.Leaf` anchored at `\Root.Cases.caseName`.
public struct PrismCasePathStructEmissionPass: GADTPass {
    public typealias Input = PrismCasePathStructEmissionInput
    public typealias Output = PrismCasePathStructEmissionOutput

    public init() {}

    public func run(
        _ input: borrowing PrismCasePathStructEmissionInput
    ) throws(GADTPassError) -> PrismCasePathStructEmissionOutput {
        let structDecl = StructDeclSyntax(casePathStruct: input.caseInfo, typeName: input.typeName)
        return PrismCasePathStructEmissionOutput(structDecl: structDecl)
    }
}

// MARK: - P6: PrismExtractWitnessEmissionPass

/// Input to the P6 (PrismExtractWitnessEmission) pass for `@Prism`.
///
/// Carries a single `CaseInfo` value and the enclosing type name.
/// The pass emits a `public enum _{CaseName}Prism: PrismExtract { … }` witness type —
/// the zero-heap static dispatch mechanism for `preview`/`review` without heap allocation.
///
/// ## D2 rationale (settled in Phase 3)
///
/// `MemberMacro` cannot emit `extension InductiveCasePath.Leaf: Prism where …` conditional
/// conformances on the foreign `InductiveCasePath` type (bug 046f4a59). The static
/// `PrismExtract` witness protocol is the canonical resolution: each case gets a
/// `_{CaseName}Prism: PrismExtract` nested enum that carries `_prismExtract` and
/// `_prismEmbed` as static methods. No conditional conformance or peer macro is needed.
/// See the architecture spec Decision Log D2 for the full evaluation.
public struct PrismExtractWitnessEmissionInput: GADTPassInput {
    /// The case to emit a `PrismExtract` witness for.
    public let caseInfo: CaseInfo
    /// The name of the annotated enum (e.g. `"NetworkError"`).
    public let typeName: String

    public init(caseInfo: CaseInfo, typeName: String) {
        self.caseInfo = caseInfo
        self.typeName = typeName
    }
}

/// Output of the P6 pass.
///
/// A single `public enum _{CaseName}Prism: PrismExtract { … }` witness declaration
/// carrying static `_prismExtract` and `_prismEmbed` implementations.
public struct PrismExtractWitnessEmissionOutput: GADTPassOutput {
    /// The `PrismExtract` witness enum declaration.
    public let witnessDecl: EnumDeclSyntax

    public init(witnessDecl: EnumDeclSyntax) {
        self.witnessDecl = witnessDecl
    }
}

/// P6 — emits the `public enum _{CaseName}Prism: PrismExtract { … }` static witness.
///
/// Delegates to `EnumDeclSyntax(prismExtractWitness:typeName:)` from
/// `InductiveCasePathSyntax`. The generated witness provides zero-heap pattern matching
/// (`_prismExtract`) and enum construction (`_prismEmbed`) for the named case, resolving
/// the conditional-extension constraint from bug 046f4a59 without a peer macro.
public struct PrismExtractWitnessEmissionPass: GADTPass {
    public typealias Input = PrismExtractWitnessEmissionInput
    public typealias Output = PrismExtractWitnessEmissionOutput

    public init() {}

    public func run(
        _ input: borrowing PrismExtractWitnessEmissionInput
    ) throws(GADTPassError) -> PrismExtractWitnessEmissionOutput {
        let witnessDecl = EnumDeclSyntax(
            prismExtractWitness: input.caseInfo,
            typeName: input.typeName
        )
        return PrismExtractWitnessEmissionOutput(witnessDecl: witnessDecl)
    }
}
