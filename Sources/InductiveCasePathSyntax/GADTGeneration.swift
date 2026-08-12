import InductiveKeyPathSyntax
import SwiftSyntax

// MARK: - GADTGeneration

/// Assembles the full induction scaffolding a `@GADT` spec enum generates: the family-bound
/// `Induction` protocol, the `Match` discriminator, the `Visitor` protocol, and one struct per
/// case with recursive `Inductive` slots lifted to constrained generic tails.
///
/// The context is built once from a parsed spec enum and exposes the four peer-declaration source
/// strings the macro returns. Generation follows the established codebase pattern (see
/// `@BorrowedWitness`): source text is assembled with string builders in this syntax target, then
/// re-parsed into `DeclSyntax` by the macro plugin.
///
/// - Note: An index is a **family associated type** iff it appears (as a whole-word token) in a
///   leaf-kind case's parameters — these are the endpoints fixed across the whole family (e.g.
///   `Root`/`Value`). A spec generic that never appears in a leaf case (e.g. `Next`) is a per-case
///   *intermediate* index: it is lifted to a generic tail parameter, never a family associated type.
public struct GADTGeneration {
    /// The namespace the peers are emitted into (the `@GADT(namespace:)` argument).
    public let namespace: String
    /// The operations protocol the generated `Induction` refines (the `@GADT(operations:)`
    /// argument), or `""` when none is given. The bare spec enum carries only its cases; the
    /// observable family requirements (and any `@BorrowedWitness` witness) live on this protocol.
    public let domainProtocol: String
    /// Extra conformances propagated verbatim onto each generated struct.
    public let extraConformances: [String]
    /// Access prefix (`"public "`, `"package "`, …) or `""`.
    public let access: String
    /// Every spec-enum generic parameter, in written order.
    public let enumGenericParams: [String]
    /// The parsed cases.
    public let cases: [GADTCaseInfo]
    /// The spec generics that are family associated types, in written order.
    public let familyAssoc: [String]
    /// `true` for the `@GADT(witness: .borrowed)` path: the generated `Induction`/`Visitor`/case
    /// structs are `~Copyable` (Plan 3.1 D2), so long inductive chains are never passed by copy.
    /// When set, tail generic constraints admit `~Copyable` conformers and every `fold`/`accept`/
    /// `visit` parameter that takes a `~Copyable` case struct or `Self` is `borrowing`. The `.none`
    /// (default) and `.copyable` paths leave this `false` and are byte-for-byte `Copyable`.
    public let borrowedWitness: Bool
    /// The stored field the writable `.borrowed` role exposes as a `var … { get set }` requirement,
    /// from the `@GADT(settable:)` argument (Plan 3.1 D6), or `nil` on every read-only path (an
    /// omitted `settable:` argument keeps those byte-for-byte unchanged). When set, the generated
    /// `Induction` declares the requirement, each case emits that field as a `var`, and the witness
    /// assembly builds the mutable peers from it. The macro cannot read the operations protocol's
    /// body — only its name — so the field is named explicitly here rather than collected from it.
    public let settableField: String?

    /// How the ``settableField`` resolves against the spec cases. A `settable:` argument that names
    /// a field no case carries — or one whose type is not identical across the cases that carry it —
    /// must be a hard error rather than a silently non-mutable family (bug `82866e2`); this enum lets
    /// the macro plugin diagnose those two failure modes distinctly.
    public enum SettableResolution: Equatable {
        /// No `settable:` argument was given — every read-only path.
        case unset
        /// The field resolves to a single, type-consistent `(name, type)`.
        case resolved(name: String, type: String)
        /// A `settable:` field was named but no case carries it as a direct (non-inductive) field.
        case notFound(field: String)
        /// The field is present but its type is not identical across the cases that carry it.
        case typeConflict(field: String, types: [String])
    }

    /// Resolves the ``settableField`` against the cases, distinguishing "resolved", "named but
    /// absent", and "present with inconsistent types". A settable requirement must be one type across
    /// the whole family, so a divergent type is an error, not an arbitrary first-match.
    public var settableResolution: SettableResolution {
        guard let settableField else { return .unset }
        var types: [String] = []
        for caseInfo in cases {
            for param in caseInfo.params where param.inductiveIndices == nil && param.label == settableField {
                types.append(param.type)
            }
        }
        guard let first = types.first else { return .notFound(field: settableField) }
        if types.contains(where: { $0 != first }) {
            return .typeConflict(field: settableField, types: types)
        }
        return .resolved(name: settableField, type: first)
    }

    /// The resolved `(name, type)` of the ``settableField``, or `nil` when unset or unresolved.
    /// Derived from ``settableResolution`` — a `notFound`/`typeConflict` field yields `nil`, and the
    /// macro plugin turns those into diagnostics before any peers are emitted.
    public var settableRequirement: (name: String, type: String)? {
        if case let .resolved(name, type) = settableResolution {
            return (name, type)
        }
        return nil
    }

    public init(
        namespace: String,
        operations: String?,
        enumDecl: EnumDeclSyntax,
        borrowedWitness: Bool = false,
        settableField: String? = nil
    ) {
        self.namespace = namespace
        self.borrowedWitness = borrowedWitness
        self.settableField = settableField
        domainProtocol = operations?.gadtBaseName ?? ""
        extraConformances = enumDecl.gadtExtraConformances
        let keyword = enumDecl.gadtAccessKeyword
        access = keyword.isEmpty ? "" : keyword + " "
        enumGenericParams = enumDecl.gadtGenericParams
        let parsedCases = enumDecl.gadtCases
        cases = parsedCases

        // A spec generic is a family associated type iff some leaf-kind case references it.
        let leafTokens = Set(
            parsedCases
                .filter { $0.kind == .leaf }
                .flatMap { $0.params.flatMap(\.typeIdentifierTokens) }
        )
        familyAssoc = enumGenericParams.filter { leafTokens.contains($0) }
    }

    /// The bound a lifted `Inductive` tail generic parameter is constrained to, e.g.
    /// `InductiveKeyPath.Induction` — with `& ~Copyable` appended on the `.borrowed` path so the
    /// tail admits the now-`~Copyable` generated case structs (Plan 3.1 D2).
    var inductionBound: String {
        borrowedWitness ? "\(namespace).Induction & ~Copyable" : "\(namespace).Induction"
    }

    /// The ownership prefix a `fold`/`accept`/`visit` parameter of a `~Copyable` case struct (or
    /// `Self`) carries: `"borrowing "` on the `.borrowed` path, else `""`. A `~Copyable` value passed
    /// by parameter must specify ownership; these arms only read the value, so they borrow it.
    var caseParamOwnership: String {
        borrowedWitness ? "borrowing " : ""
    }

    /// The generic-tail parameter name for one `Inductive` slot: PascalCase of the slot's label
    /// (`tail` → `Tail`, `left` → `Left`, `right` → `Right`), or `Tail`/`Tail{n+1}` when unlabeled.
    static func tailParamName(for slot: GADTParam, slotIndex: Int) -> String {
        if let label = slot.label {
            return label.upperCamelCased
        }
        return slotIndex == 0 ? "Tail" : "Tail\(slotIndex + 1)"
    }

    /// The public (access-respecting) memberwise `init` source line(s) for a generated case struct.
    ///
    /// A generated struct otherwise gets only Swift's synthesized *internal* memberwise init, which
    /// cannot be called across modules — but `#keypath`/`#casePath` and library consumers construct
    /// the case structs by name (`InductiveKeyPath.Leaf(step:name:)`). Emitting the memberwise init
    /// at the struct's own access makes that construction legal from any module. Trailing newline so
    /// it splices between the stored properties and `match`.
    /// - Parameter consumingTypes: parameter *types* (the lifted tail names) that are `~Copyable` on
    ///   the `.borrowed` path and must therefore be `consuming` — the init stores them, moving them in.
    static func gadtInitBlock(
        pairs: [(name: String, type: String)],
        access: String,
        consumingTypes: Set<String> = []
    ) -> String {
        let params = pairs.map { pair in
            let ownership = consumingTypes.contains(pair.type) ? "consuming " : ""
            return "\(pair.name): \(ownership)\(pair.type)"
        }.joined(separator: ", ")
        let assigns = pairs.map { "        self.\($0.name) = \($0.name)" }.joined(separator: "\n")
        let body = pairs.isEmpty ? "" : "\n\(assigns)\n    "
        return "    \(access)init(\(params)) {\(body)}\n"
    }
}

// MARK: - Stored-property lines

extension GADTCaseInfo {
    /// The stored-property (name, written type) pairs for this case's generated struct, in written
    /// order.
    ///
    /// A labelled parameter keeps its label as the property name; an unlabelled parameter becomes
    /// `value` (single) or `value0`, `value1`, … (multiple). An `Inductive` slot's property is
    /// typed as its lifted tail parameter (`tailNames` in slot order); every other parameter keeps
    /// its written type. Shared by the stored-property lines and the generated memberwise `init`.
    func gadtPropertyNameTypes(tailNames: [String]) -> [(name: String, type: String)] {
        var slotCursor = 0
        var unlabeledCursor = 0
        let unlabeledCount = params.filter { $0.label == nil }.count
        return params.map { param in
            let name = param.gadtPropertyName(unlabeledCount: unlabeledCount, unlabeledCursor: &unlabeledCursor)
            let type = param.gadtPropertyType(tailNames: tailNames, slotCursor: &slotCursor)
            return (name, type)
        }
    }
}

// MARK: - Peer declaration builders

public extension GADTGeneration {
    /// All peer declarations, in emission order: `Induction`, `Match`, `Visitor`, then one struct
    /// per case.
    var peerDeclarations: [String] {
        var decls = [inductionProtocol, matchEnum, visitorProtocol]
        decls.append(contentsOf: cases.map { structDeclaration(for: $0) })
        return decls
    }

    /// `protocol Induction<familyAssoc…>: <Domain>, InductiveElement { … }` — the family bound.
    ///
    /// Refines the user's domain protocol and `InductiveElement`, declares the family associated
    /// types as primary, and requires `match`, a per-case-armed `fold`, and `accept`.
    var inductionProtocol: String {
        let primary = familyAssoc.isEmpty ? "" : "<\(familyAssoc.joined(separator: ", "))>"
        let inherited = domainProtocol.isEmpty
            ? "InductiveElement"
            : "\(domainProtocol), InductiveElement"
        let assocDecls = familyAssoc.map { "    associatedtype \($0)" }.joined(separator: "\n")
        let foldArms = cases.map { "        \(foldArm(for: $0, selfType: "Self"))" }
            .joined(separator: ",\n")
        let visitorWhere = familyAssoc.map { "V.\($0) == \($0)" }.joined(separator: ", ")
        let whereSuffix = visitorWhere.isEmpty ? "" : "\n        where \(visitorWhere)"
        let assocBlock = assocDecls.isEmpty ? "" : "\n\(assocDecls)\n"
        // The writable `.borrowed` role inlines one settable requirement (Plan 3.1 D6); read paths
        // leave `settableRequirement` nil.
        let settableDecl = settableRequirement.map { "    var \($0.name): \($0.type) { get set }\n" } ?? ""
        // The linear path families gain the peel primitive (D2); every other shape leaves it empty.
        let peelBlock = emitsPeel ? "\n\(inductionPeelRequirements)\n" : ""
        // Protocol requirements carry no access modifier — they inherit the protocol's access.
        return """
        \(access)protocol Induction\(primary): \(inherited) {\(assocBlock)
        \(settableDecl)    var match: \(namespace).Match { get }
            func fold<R>(
        \(foldArms)
            ) -> R
            func accept<V: \(namespace).Visitor>(_ visitor: inout V) -> V.Result\(whereSuffix)\(peelBlock)
        }
        """
    }

    /// `enum Match: Sendable { case … }` — one case per ADT case.
    var matchEnum: String {
        let arms = cases.map { "    case \($0.name)" }.joined(separator: "\n")
        return """
        \(access)enum Match: Sendable {
        \(arms)
        }
        """
    }

    /// `protocol Visitor { associatedtype familyAssoc…; associatedtype Result; visit… }`.
    ///
    /// Family associated types plus `Result`; one visit method per case. Recursive cases are
    /// generic over the lifted tails, constrained to the family bound.
    var visitorProtocol: String {
        // Protocol requirements carry no access modifier — they inherit the protocol's access.
        var assocDecls = familyAssoc.map { "    associatedtype \($0)" }
        assocDecls.append("    associatedtype Result")
        let methods = cases.map { "    \(visitMethodRequirement(for: $0))" }.joined(separator: "\n")
        return """
        \(access)protocol Visitor {
        \(assocDecls.joined(separator: "\n"))
        \(methods)
        }
        """
    }

    /// One generated case struct with its `Inductive`-lifted generic tails and `match`/`fold`/
    /// `accept` wiring.
    func structDeclaration(for caseInfo: GADTCaseInfo) -> String {
        let shape = GADTStructShape(caseInfo: caseInfo, generation: self)
        return """
        \(access)struct \(shape.structName)\(shape.genericParamDecl): \(shape.conformanceList(self))\(shape.whereClause) {
        \(shape.storedHeader(generation: self, caseInfo: caseInfo))\(
            shape.operationMembers(generation: self, caseInfo: caseInfo)
        )
        }
        """
    }
}
