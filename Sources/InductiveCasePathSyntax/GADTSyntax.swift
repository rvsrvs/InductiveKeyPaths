import InductiveKeyPathSyntax
import SwiftSyntax

// MARK: - GADT data types

public struct GADTCaseInfo: Sendable {
    public let name: String
    public let structName: String
    public let params: [GADTParam]

    public init(name: String, structName: String, params: [GADTParam]) {
        self.name = name
        self.structName = structName
        self.params = params
    }

    /// The `Inductive` slots this case declares, in written order.
    public var inductiveSlots: [GADTParam] {
        params.filter { $0.inductiveIndices != nil }
    }

    /// Classifies the case by its `Inductive`-slot count (leaf / inductive / multi-recursive).
    public var kind: GADTCaseKind {
        switch inductiveSlots.count {
            case 0: .leaf
            case 1: .inductive
            default: .multiRecursive
        }
    }

    /// The spec-enum generic parameters this case actually uses, in `enumGenericParams` order.
    ///
    /// A generic parameter is "used" if it appears as a whole-word token anywhere in a
    /// parameter's written type — including inside an `Inductive<…>` slot's indices. Parameters
    /// a case does not use are dropped from that case's generated struct (e.g. a `Leaf` case that
    /// never mentions `Next` drops `Next`).
    public func usedGenericParams(_ enumGenericParams: [String]) -> [String] {
        let tokens = Set(params.flatMap(\.typeIdentifierTokens))
        return enumGenericParams.filter { tokens.contains($0) }
    }
}

public struct GADTParam: Sendable {
    public let label: String?
    public let internalName: String
    public let type: String
    /// Non-nil when the parameter type is `some X` — holds the base protocol name.
    public let opaqueProtocol: String?
    /// Non-nil when the parameter type is `some X<A, B>` — holds the primary assoc type arguments.
    /// Positionally maps to the enum's generic parameters for `where`-clause generation.
    public let opaqueTypeArgs: [String]?
    /// Non-nil when the parameter type is the `Inductive<A, B, …>` slot marker — holds the
    /// written index type arguments (e.g. `["Next", "Value"]`). The macro lifts such a slot to a
    /// constrained generic tail on the generated case struct.
    public let inductiveIndices: [String]?

    public init(
        label: String?,
        internalName: String,
        type: String,
        opaqueProtocol: String?,
        opaqueTypeArgs: [String]? = nil,
        inductiveIndices: [String]? = nil
    ) {
        self.label = label
        self.internalName = internalName
        self.type = type
        self.opaqueProtocol = opaqueProtocol
        self.opaqueTypeArgs = opaqueTypeArgs
        self.inductiveIndices = inductiveIndices
    }
}

public extension GADTParam {
    /// Whole-word identifier tokens appearing in this parameter's written type.
    ///
    /// Splits `type` on any non-identifier character so generic-parameter usage can be detected
    /// (e.g. `KeyPath<Root, Value>` → `["KeyPath", "Root", "Value"]`). Used to decide which of a
    /// spec enum's generic parameters a given case actually references.
    var typeIdentifierTokens: [String] {
        type.split { !($0.isLetter || $0.isNumber || $0 == "_") }
            .map(String.init)
    }
}

// MARK: - GADTCaseKind

/// Classification of a spec-enum case by how many ``TypeFamilies/Inductive`` slots it declares.
public enum GADTCaseKind: Sendable, Equatable {
    /// No `Inductive` slot — a base case.
    case leaf
    /// Exactly one `Inductive` slot — a single-recursive case.
    case inductive
    /// Two or more `Inductive` slots — multiple independent recursive tails.
    case multiRecursive
}

// MARK: - String + GADT

private let gadtSystemProtocols: Set = [
    "Sendable", "Hashable", "Equatable", "Comparable",
    "Codable", "Encodable", "Decodable",
    "CustomStringConvertible", "AnyObject", "Error",
]

public extension String {
    /// Strips generic parameters from a type string: `"Foo<A>"` → `"Foo"`.
    var gadtBaseName: String {
        String(prefix(while: { $0 != "<" && !$0.isWhitespace }).drop(while: \.isWhitespace))
    }

    /// Strips leading `@attribute` tokens and whitespace from a type string.
    ///
    /// `"@unchecked Sendable"` → `"Sendable"`.
    /// Used before system-protocol checks so attributed conformances are not
    /// mistakenly treated as target protocols.
    var gadtStrippingAttributes: String {
        var s = self
        while s.hasPrefix("@") {
            // drop @word, then whitespace
            s = String(s.drop(while: { $0 != " " && $0 != "\t" }).drop(while: \.isWhitespace))
        }
        return s
    }
}

// MARK: - TypeSyntax + GADT

public extension TypeSyntax {
    /// Returns the base protocol name if this is a `some X` type, nil otherwise.
    var gadtOpaqueProtocol: String? {
        guard let someAny = self.as(SomeOrAnyTypeSyntax.self),
              someAny.someOrAnySpecifier.text == "some" else { return nil }
        return someAny.constraint.trimmedDescription.gadtBaseName
    }

    /// Returns the primary associated type arguments if this is a `some X<A, B>` type, nil otherwise.
    ///
    /// For `some InductiveKeyPathElement<Next, Value>` returns `["Next", "Value"]`.
    var gadtOpaqueTypeArgs: [String]? {
        guard let someAny = self.as(SomeOrAnyTypeSyntax.self),
              someAny.someOrAnySpecifier.text == "some" else { return nil }
        let constraintDesc = someAny.constraint.trimmedDescription
        guard let angleOpen = constraintDesc.firstIndex(of: "<"),
              let angleClose = constraintDesc.lastIndex(of: ">"),
              angleOpen < angleClose else { return nil }
        let argsText = constraintDesc[constraintDesc.index(after: angleOpen) ..< angleClose]
        return argsText.split(separator: ",").map { String(
            $0.drop(while: \.isWhitespace).reversed().drop(while: \.isWhitespace).reversed()
        ) }
    }

    /// Returns the written index type arguments if this type is the `Inductive<A, B, …>` slot
    /// marker, nil otherwise.
    ///
    /// For `Inductive<Next, Value>` returns `["Next", "Value"]`; for a bare `Inductive` returns
    /// `[]`. Only a base name of exactly `Inductive` is recognised, so a user type merely
    /// prefixed `Inductive…` is not mistaken for the marker.
    var gadtInductiveIndices: [String]? {
        guard let identifier = self.as(IdentifierTypeSyntax.self),
              identifier.name.text == "Inductive" else { return nil }
        guard let args = identifier.genericArgumentClause?.arguments else { return [] }
        return args.map(\.argument.trimmedDescription)
    }
}

// MARK: - EnumDeclSyntax + GADT

public extension EnumDeclSyntax {
    /// First non-system protocol from the inheritance clause, nil if none.
    ///
    /// Attributed conformances (e.g. `@unchecked Sendable`) are recognised as
    /// system entries and skipped; only the bare protocol name is checked.
    var gadtTargetProtocol: String? {
        guard let clause = inheritanceClause else { return nil }
        return clause.inheritedTypes
            .map(\.type.trimmedDescription)
            .first {
                let bare = $0.gadtStrippingAttributes.gadtBaseName
                return !gadtSystemProtocols.contains(bare)
            }
    }

    /// All conformances from the inheritance clause except the target protocol.
    ///
    /// These are emitted verbatim on each generated peer struct so that
    /// `@unchecked Sendable`, `Equatable`, `Hashable`, etc. propagate from
    /// the enum declaration to every struct it produces.
    var gadtExtraConformances: [String] {
        guard let clause = inheritanceClause,
              let target = gadtTargetProtocol else { return [] }
        let targetBase = target.gadtBaseName
        return clause.inheritedTypes
            .map(\.type.trimmedDescription)
            .filter { entry in
                let bare = entry.gadtStrippingAttributes.gadtBaseName
                // keep everything that is NOT the target protocol
                return bare != targetBase
            }
    }

    /// Access keyword (`"public"`, `"package"`, etc.) or empty string.
    var gadtAccessKeyword: String {
        modifiers.first {
            let t = $0.name.text
            return t == "public" || t == "open" || t == "package"
        }?.name.text ?? ""
    }

    /// Enum-level generic parameter names (e.g. `["Root", "Value"]`).
    var gadtGenericParams: [String] {
        genericParameterClause.map { $0.parameters.map(\.name.text) } ?? []
    }

    /// All GADT case infos extracted from this enum declaration.
    var gadtCases: [GADTCaseInfo] {
        var result: [GADTCaseInfo] = []
        for member in memberBlock.members {
            guard let caseDecl = member.decl.as(EnumCaseDeclSyntax.self) else { continue }
            for element in caseDecl.elements {
                let caseName = element.name.text
                let rawParams: [EnumCaseParameterSyntax] = element.parameterClause
                    .map { Array($0.parameters) } ?? []
                let params: [GADTParam] = rawParams.map { p in
                    let firstName = p.firstName?.text
                    let secondName = p.secondName?.text
                    let internalName = secondName ?? firstName ?? "_"
                    let label: String? = firstName == "_" ? nil : firstName
                    return GADTParam(
                        label: label,
                        internalName: internalName,
                        type: p.type.trimmedDescription,
                        opaqueProtocol: p.type.gadtOpaqueProtocol,
                        opaqueTypeArgs: p.type.gadtOpaqueTypeArgs,
                        inductiveIndices: p.type.gadtInductiveIndices
                    )
                }
                result.append(GADTCaseInfo(
                    name: caseName,
                    structName: caseName.upperCamelCased,
                    params: params
                ))
            }
        }
        return result
    }

    /// Case-parameter type nodes in which an `Inductive` marker occurs in a strictly *negative*
    /// (function-argument) position.
    ///
    /// A legitimate inductive type never places a recursive position left of an arrow. This walks
    /// every case parameter's written type; whenever an `Inductive<…>` appears anywhere within a
    /// function type's parameter clause it collects that parameter's type node so the macro can
    /// emit `recurInNegativePosition` against a precise source range (D6).
    var gadtNegativePositionInductiveTypes: [TypeSyntax] {
        var offenders: [TypeSyntax] = []
        for member in memberBlock.members {
            guard let caseDecl = member.decl.as(EnumCaseDeclSyntax.self) else { continue }
            for element in caseDecl.elements {
                let rawParams = element.parameterClause.map { Array($0.parameters) } ?? []
                for param in rawParams where param.type.gadtContainsInductiveInNegativePosition {
                    offenders.append(param.type)
                }
            }
        }
        return offenders
    }
}

// MARK: - AttributeSyntax + GADT

public extension AttributeSyntax {
    /// The namespace name from the `@GADT(namespace:)` argument, or nil if absent.
    ///
    /// The argument is a metatype value (`namespace: InductiveKeyPath.self`); this returns the
    /// bare type name (`"InductiveKeyPath"`) — a trailing `.self` is stripped — without evaluating
    /// the metatype.
    var gadtNamespaceArgument: String? {
        guard let arguments = arguments?.as(LabeledExprListSyntax.self) else { return nil }
        guard let expression = arguments
            .first(where: { $0.label?.text == "namespace" })?
            .expression else { return nil }
        // A metatype argument is written `Namespace.self`; peel the `.self` member access to the
        // base type name. A bare identifier is returned as-is.
        if let member = expression.as(MemberAccessExprSyntax.self),
           member.declName.baseName.text == "self",
           let base = member.base
        {
            return base.trimmedDescription
        }
        return expression.trimmedDescription
    }
}

// MARK: - AttributeSyntax + witness

/// The three witness-generation modes `@GADT(witness:)` accepts, parsed metatype-free from the
/// written case name.
public enum GADTWitnessMode: String, Sendable {
    case none
    case borrowed
    case copyable
}

public extension AttributeSyntax {
    /// The witness mode from the `@GADT(witness:)` argument; ``GADTWitnessMode/none`` when absent.
    ///
    /// The argument is written `witness: .borrowed`; this reads the trailing member name from the
    /// attribute syntax without evaluating the enum value. An unrecognised spelling falls back to
    /// ``GADTWitnessMode/none``.
    var gadtWitnessArgument: GADTWitnessMode {
        guard let arguments = arguments?.as(LabeledExprListSyntax.self),
              let expression = arguments
              .first(where: { $0.label?.text == "witness" })?
              .expression else { return .none }
        // A `.borrowed` argument is a member-access with an implicit base; read the member name.
        if let member = expression.as(MemberAccessExprSyntax.self),
           let mode = GADTWitnessMode(rawValue: member.declName.baseName.text)
        {
            return mode
        }
        return .none
    }
}

// MARK: - TypeSyntax + strict positivity

private extension TypeSyntax {
    /// Whether an `Inductive` marker appears inside a function-type argument position anywhere
    /// within this type.
    var gadtContainsInductiveInNegativePosition: Bool {
        Syntax(self).gadtContainsInductiveInNegativePosition
    }
}

private extension Syntax {
    /// Whether an `Inductive` marker appears inside a function-type argument (negative) position
    /// anywhere within this node's subtree.
    ///
    /// Recurses over the syntax tree by hand (rather than via a mutable `SyntaxVisitor` subclass,
    /// which would require a `class` in a non-macro production target): at each `FunctionTypeSyntax`
    /// it checks whether any argument-clause type contains an `Inductive` marker.
    var gadtContainsInductiveInNegativePosition: Bool {
        if let functionType = self.as(FunctionTypeSyntax.self),
           functionType.parameters.contains(where: { Syntax($0.type).gadtContainsInductiveMarker })
        {
            return true
        }
        return children(viewMode: .sourceAccurate)
            .contains { $0.gadtContainsInductiveInNegativePosition }
    }

    /// Whether an `Inductive` marker occurs anywhere within this node's subtree.
    var gadtContainsInductiveMarker: Bool {
        if let identifier = self.as(IdentifierTypeSyntax.self),
           identifier.name.text == "Inductive"
        {
            return true
        }
        return children(viewMode: .sourceAccurate)
            .contains { $0.gadtContainsInductiveMarker }
    }
}
