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

    public init(
        namespace: String,
        operations: String?,
        enumDecl: EnumDeclSyntax,
        borrowedWitness: Bool = false
    ) {
        self.namespace = namespace
        self.borrowedWitness = borrowedWitness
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

// MARK: - Per-case struct shape

/// The generic-parameter, where-clause, and property assembly for one generated case struct.
///
/// Each `Inductive<i0, i1, …>` slot is lifted to one generic tail `Tail_n: <NS>.Induction`. The
/// slot's indices map positionally to the family associated types: index `k` yields either a
/// `typealias` (a single-slot case whose family index is defined entirely by its tail) or a
/// `Tail_n.<assoc_k> == <index_k>` requirement (intermediate indices, and every index of a
/// multi-recursive case).
struct GADTStructShape {
    let structName: String
    /// Generic parameter clause, e.g. `<Root, Next, Tail: NS.Induction>` or `""`.
    let genericParamDecl: String
    /// Where clause with a leading space, e.g. ` where Tail.Root == Next`, or `""`.
    let whereClause: String
    /// `typealias` lines (each already indented), e.g. `    typealias Value = Tail.Value`.
    let typealiases: [String]
    /// Stored-property lines (each already indented).
    let properties: [String]
    /// The tail parameter names introduced for this case's `Inductive` slots, in slot order.
    let tailParamNames: [String]

    init(caseInfo: GADTCaseInfo, generation: GADTGeneration) {
        let used = caseInfo.usedGenericParams(generation.enumGenericParams)
        let slots = Self.analyzeSlots(caseInfo: caseInfo, generation: generation)
        let genericParams = Self.genericParams(
            caseInfo: caseInfo, generation: generation, used: used, slots: slots
        )

        structName = caseInfo.structName
        genericParamDecl = genericParams.isEmpty ? "" : "<\(genericParams.joined(separator: ", "))>"
        whereClause = slots.whereClauses.isEmpty ? "" : " where \(slots.whereClauses.joined(separator: ", "))"
        typealiases = slots.typealiasLines
        tailParamNames = slots.tailNames
        properties = [String](
            gadtStoredProperties: caseInfo, access: generation.access, tailNames: slots.tailNames
        )
    }

    /// The per-`Inductive`-slot analysis: the lifted tail names, the `Tail.assoc == index` where
    /// clauses, the `typealias index = Tail.assoc` lines, and the family indices thereby dropped.
    private struct SlotAnalysis {
        var tailNames: [String] = []
        var whereClauses: [String] = []
        var typealiasLines: [String] = []
        var droppedFamilyIndices: Set<String> = []
    }

    /// Walks each `Inductive` slot, mapping its indices positionally to the family associated types:
    /// a single-slot case whose index is defined entirely by its tail yields a `typealias`; every
    /// other index yields a `Tail.assoc == index` constraint.
    private static func analyzeSlots(caseInfo: GADTCaseInfo, generation: GADTGeneration) -> SlotAnalysis {
        let familyAssoc = generation.familyAssoc
        let slots = caseInfo.inductiveSlots
        let singleSlot = slots.count == 1
        // Family indices appearing only inside inductive slots (not in a direct field).
        let directFieldTokens = Set(
            caseInfo.params
                .filter { $0.inductiveIndices == nil }
                .flatMap(\.typeIdentifierTokens)
        )
        var analysis = SlotAnalysis()
        for (slotIndex, slot) in slots.enumerated() {
            let tailName = GADTGeneration.tailParamName(for: slot, slotIndex: slotIndex)
            analysis.tailNames.append(tailName)
            for (position, index) in (slot.inductiveIndices ?? []).enumerated() {
                guard position < familyAssoc.count else { break }
                let assoc = familyAssoc[position]
                let onlyInSlots = familyAssoc.contains(index) && !directFieldTokens.contains(index)
                if onlyInSlots, singleSlot {
                    analysis.typealiasLines.append("    \(generation.access)typealias \(index) = \(tailName).\(assoc)")
                    analysis.droppedFamilyIndices.insert(index)
                } else {
                    analysis.whereClauses.append("\(tailName).\(assoc) == \(index)")
                }
            }
        }
        return analysis
    }

    /// The generated struct's generic-parameter list: family assocs used by the case (minus
    /// typealiased ones), then intermediates, then one constrained tail per `Inductive` slot.
    private static func genericParams(
        caseInfo _: GADTCaseInfo,
        generation: GADTGeneration,
        used: [String],
        slots: SlotAnalysis
    ) -> [String] {
        let familyAssoc = generation.familyAssoc
        let intermediates = used.filter { !familyAssoc.contains($0) }
        let inductionType = generation.inductionBound
        var params = familyAssoc.filter { used.contains($0) && !slots.droppedFamilyIndices.contains($0) }
        params.append(contentsOf: intermediates)
        params.append(contentsOf: slots.tailNames.map { "\($0): \(inductionType)" })
        return params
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
            let propName: String
            if let label = param.label {
                propName = label
            } else if unlabeledCount == 1 {
                propName = "value"
            } else {
                propName = "value\(unlabeledCursor)"
                unlabeledCursor += 1
            }
            let propType: String
            if param.inductiveIndices != nil {
                propType = tailNames[slotCursor]
                slotCursor += 1
            } else {
                propType = param.type
            }
            return (propName, propType)
        }
    }
}

private extension [String] {
    /// The stored-property source lines for a generated case struct, in written order.
    init(gadtStoredProperties caseInfo: GADTCaseInfo, access: String, tailNames: [String]) {
        self = caseInfo.gadtPropertyNameTypes(tailNames: tailNames)
            .map { "    \(access)let \($0.name): \($0.type)" }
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
        // Protocol requirements carry no access modifier — they inherit the protocol's access.
        return """
        \(access)protocol Induction\(primary): \(inherited) {\(assocBlock)
            var match: \(namespace).Match { get }
            func fold<R>(
        \(foldArms)
            ) -> R
            func accept<V: \(namespace).Visitor>(_ visitor: inout V) -> V.Result\(whereSuffix)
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
        let conformanceList = extraConformances.isEmpty
            ? "Induction"
            : extraConformances.joined(separator: ", ") + ", Induction"
        let typealiasBlock = shape.typealiases.isEmpty ? "" : shape.typealiases.joined(separator: "\n") + "\n"
        let propsBlock = shape.properties.isEmpty ? "" : shape.properties.joined(separator: "\n") + "\n"
        // On the `.borrowed` path the lifted tails are `~Copyable`, so the init consumes them.
        let consumingTypes = borrowedWitness ? Set(shape.tailParamNames) : []
        let initBlock = Self.gadtInitBlock(
            pairs: caseInfo.gadtPropertyNameTypes(tailNames: shape.tailParamNames),
            access: access,
            consumingTypes: consumingTypes
        )
        let matchValue = caseInfo.name
        // Leaf arms take the concrete leaf struct; recursive arms take `Self` — matching the
        // `Induction` requirement so each struct's witness unifies without inference ambiguity.
        let foldArms = cases.map { armCase in
            "        \(armCase.name): (\(caseParamOwnership)\(foldArmType(for: armCase, selfType: "Self"))) -> R"
        }.joined(separator: ",\n")
        let foldBody = "\(caseInfo.name)(self)"
        let usedAssoc = caseInfo.usedGenericParams(enumGenericParams)
        let visitorWhere = familyAssoc
            .filter { usedAssoc.contains($0) }
            .map { "V.\($0) == \(structFamilyBinding(for: caseInfo, assoc: $0))" }
            .joined(separator: ", ")
        let acceptWhere = visitorWhere.isEmpty ? "" : " where \(visitorWhere)"
        let visitCall = "visitor.\(visitMethodName(for: caseInfo))(self)"
        return """
        \(access)struct \(shape.structName)\(shape.genericParamDecl): \(conformanceList)\(shape.whereClause) {
        \(typealiasBlock)\(propsBlock)\(initBlock)    \(access)var match: \(namespace).Match { .\(matchValue) }
            \(access)func fold<R>(
        \(foldArms)
            ) -> R {
                \(foldBody)
            }
            \(access)func accept<V: \(namespace).Visitor>(_ visitor: inout V) -> V.Result\(acceptWhere) {
                \(visitCall)
            }
        }
        """
    }
}

// MARK: - Shared fragment builders

private extension GADTGeneration {
    /// The family-assoc argument list a case's struct is spelled with, e.g. `<Root, Value>`.
    ///
    /// Only the family associated types the case actually uses are supplied; intermediate and tail
    /// generics are left to the caller's context (they are method-generic or bound elsewhere).
    func structNameQualified(_ caseInfo: GADTCaseInfo) -> String {
        let used = caseInfo.usedGenericParams(enumGenericParams)
        let familyArgs = familyAssoc.filter { used.contains($0) }
        let args = familyArgs.isEmpty ? "" : "<\(familyArgs.joined(separator: ", "))>"
        return "\(namespace).\(caseInfo.structName)\(args)"
    }

    /// The `fold` arm label + closure type for a case, as seen from a conforming struct.
    ///
    /// A leaf case's arm takes the concrete leaf struct; a recursive case's arm takes `Self`. On the
    /// `.borrowed` path the arm parameter is `borrowing` (the case struct is `~Copyable`, Plan 3.1 D2).
    func foldArm(for caseInfo: GADTCaseInfo, selfType: String) -> String {
        "\(caseInfo.name): (\(caseParamOwnership)\(foldArmType(for: caseInfo, selfType: selfType))) -> R"
    }

    /// The closure-parameter type for a case's `fold` arm.
    func foldArmType(for caseInfo: GADTCaseInfo, selfType: String) -> String {
        caseInfo.kind == .leaf ? structNameQualified(caseInfo) : selfType
    }

    /// The visit-method name for a case: `visit` + PascalCase(caseName).
    func visitMethodName(for caseInfo: GADTCaseInfo) -> String {
        "visit\(caseInfo.name.upperCamelCased)"
    }

    /// The `Visitor` protocol requirement for a case's visit method.
    ///
    /// Leaf cases take the concrete leaf struct. Recursive cases are generic over each lifted tail
    /// (and any intermediate indices), with every `Inductive` index constrained to the family
    /// associated type via a where clause (`Tail.assoc == index`).
    func visitMethodRequirement(for caseInfo: GADTCaseInfo) -> String {
        // Protocol requirements carry no access modifier — they inherit the protocol's access.
        let name = visitMethodName(for: caseInfo)
        let paramName = caseInfo.name
        if caseInfo.kind == .leaf {
            return "mutating func \(name)(_ \(paramName): \(caseParamOwnership)\(structNameQualified(caseInfo))) -> Result"
        }
        let shape = GADTStructShape(caseInfo: caseInfo, generation: self)
        let used = caseInfo.usedGenericParams(enumGenericParams)
        let intermediates = used.filter { !familyAssoc.contains($0) }
        var methodGenerics = intermediates
        for tail in shape.tailParamNames {
            methodGenerics.append("\(tail): \(inductionBound)")
        }
        let genericClause = methodGenerics.isEmpty ? "" : "<\(methodGenerics.joined(separator: ", "))>"

        // Struct type arguments: for each declared struct generic param, use the family assoc,
        // intermediate, or tail name directly.
        let structArgs = structTypeArguments(for: caseInfo, shape: shape)
        let structType = structArgs.isEmpty
            ? "\(namespace).\(caseInfo.structName)"
            : "\(namespace).\(caseInfo.structName)<\(structArgs.joined(separator: ", "))>"

        // Where clause: every Inductive index tied to the tail's family assoc.
        var whereReqs: [String] = []
        let slots = caseInfo.inductiveSlots
        for (slotIndex, slot) in slots.enumerated() {
            let tailName = GADTGeneration.tailParamName(for: slot, slotIndex: slotIndex)
            for (position, index) in (slot.inductiveIndices ?? []).enumerated() {
                guard position < familyAssoc.count else { break }
                whereReqs.append("\(tailName).\(familyAssoc[position]) == \(index)")
            }
        }
        let whereClause = whereReqs.isEmpty ? "" : " where \(whereReqs.joined(separator: ", "))"
        return "mutating func \(name)\(genericClause)(_ \(paramName): \(caseParamOwnership)\(structType)) -> Result\(whereClause)"
    }

    /// The type arguments to spell a case's struct with inside a `Visitor` requirement: family
    /// assocs (the Visitor's own associated types), intermediates (method-generic), and tails.
    func structTypeArguments(for caseInfo: GADTCaseInfo, shape: GADTStructShape) -> [String] {
        let used = caseInfo.usedGenericParams(enumGenericParams)
        // Reproduce the struct's declared generic-param order: kept family assocs, intermediates,
        // tails — matching `GADTStructShape`.
        let directFieldTokens = Set(
            caseInfo.params
                .filter { $0.inductiveIndices == nil }
                .flatMap(\.typeIdentifierTokens)
        )
        let singleSlot = caseInfo.inductiveSlots.count == 1
        var args: [String] = []
        for assoc in familyAssoc where used.contains(assoc) {
            let onlyInSlots = !directFieldTokens.contains(assoc)
            if onlyInSlots, singleSlot {
                continue
            }
            args.append(assoc)
        }
        args.append(contentsOf: used.filter { !familyAssoc.contains($0) })
        args.append(contentsOf: shape.tailParamNames)
        return args
    }

    /// The struct-side binding for a family associated type in an `accept` where clause.
    ///
    /// A single-slot case whose family index is defined entirely by its tail exposes that index as a
    /// `typealias` (e.g. `typealias Value = Tail.Value`), so the struct still names it directly and
    /// the binding is the family-assoc name. A family index the case does not use at all is filtered
    /// out by the caller before this is reached; this asserts the case genuinely uses `assoc`.
    func structFamilyBinding(for caseInfo: GADTCaseInfo, assoc: String) -> String {
        precondition(
            caseInfo.usedGenericParams(enumGenericParams).contains(assoc),
            "structFamilyBinding called for an assoc the case does not use"
        )
        return assoc
    }
}
