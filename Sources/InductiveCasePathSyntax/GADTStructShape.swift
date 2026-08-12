import InductiveKeyPathSyntax
import SwiftSyntax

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
            gadtStoredProperties: caseInfo,
            access: generation.access,
            tailNames: slots.tailNames,
            settableField: generation.settableRequirement?.name
        )
    }

    func conformanceList(_ generation: GADTGeneration) -> String {
        generation.extraConformances.isEmpty
            ? "Induction"
            : generation.extraConformances.joined(separator: ", ") + ", Induction"
    }

    func storedHeader(generation: GADTGeneration, caseInfo: GADTCaseInfo) -> String {
        let typealiasBlock = typealiases.isEmpty ? "" : typealiases.joined(separator: "\n") + "\n"
        let propsBlock = properties.isEmpty ? "" : properties.joined(separator: "\n") + "\n"
        let consumingTypes = generation.borrowedWitness ? Set(tailParamNames) : []
        let initBlock = GADTGeneration.gadtInitBlock(
            pairs: caseInfo.gadtPropertyNameTypes(tailNames: tailParamNames),
            access: generation.access,
            consumingTypes: consumingTypes
        )
        return "\(typealiasBlock)\(propsBlock)\(initBlock)"
    }

    func operationMembers(generation: GADTGeneration, caseInfo: GADTCaseInfo) -> String {
        let foldArms = generation.cases.map { generation.foldArm(for: $0, selfType: "Self") }
            .map { "        \($0)" }
            .joined(separator: ",\n")
        let peelBlock = generation.emitsPeel ? "\n\(generation.peelImplementation(for: caseInfo))" : ""
        return """
            \(generation.access)var match: \(generation.namespace).Match { .\(caseInfo.name) }
            \(generation.access)func fold<R>(
        \(foldArms)
            ) -> R {
                \(caseInfo.name)(self)
            }
            \(generation.access)func accept<V: \(generation.namespace).Visitor>(_ visitor: inout V) -> V.Result\(
                Self.acceptWhere(generation: generation, caseInfo: caseInfo)
            ) {
                visitor.\(generation.visitMethodName(for: caseInfo))(self)
            }\(peelBlock)
        """
    }

    private static func acceptWhere(generation: GADTGeneration, caseInfo: GADTCaseInfo) -> String {
        let usedAssoc = caseInfo.usedGenericParams(generation.enumGenericParams)
        let visitorWhere = generation.familyAssoc
            .filter { usedAssoc.contains($0) }
            .map { "V.\($0) == \(generation.structFamilyBinding(for: caseInfo, assoc: $0))" }
            .joined(separator: ", ")
        return visitorWhere.isEmpty ? "" : " where \(visitorWhere)"
    }

    /// The per-`Inductive`-slot analysis: the lifted tail names, the `Tail.assoc == index` where
    /// clauses, the `typealias index = Tail.assoc` lines, and the family indices thereby dropped.
    private struct SlotAnalysis {
        var tailNames: [String] = []
        var whereClauses: [String] = []
        var typealiasLines: [String] = []
        var droppedFamilyIndices: Set<String> = []

        mutating func record(slot: GADTParam, tailName: String, context: SlotContext) {
            for (position, index) in (slot.inductiveIndices ?? []).enumerated() {
                guard position < context.familyAssoc.count else { break }
                let assoc = context.familyAssoc[position]
                let onlyInSlots = context.familyAssoc.contains(index) && !context.directFieldTokens.contains(index)
                if onlyInSlots, context.singleSlot {
                    typealiasLines.append("    \(context.access)typealias \(index) = \(tailName).\(assoc)")
                    droppedFamilyIndices.insert(index)
                } else {
                    whereClauses.append("\(tailName).\(assoc) == \(index)")
                }
            }
        }
    }

    /// Walks each `Inductive` slot, mapping its indices positionally to the family associated types:
    /// a single-slot case whose index is defined entirely by its tail yields a `typealias`; every
    /// other index yields a `Tail.assoc == index` constraint.
    private static func analyzeSlots(caseInfo: GADTCaseInfo, generation: GADTGeneration) -> SlotAnalysis {
        var analysis = SlotAnalysis()
        let ctx = SlotContext(caseInfo: caseInfo, generation: generation)
        for (slotIndex, slot) in caseInfo.inductiveSlots.enumerated() {
            let tailName = GADTGeneration.tailParamName(for: slot, slotIndex: slotIndex)
            analysis.tailNames.append(tailName)
            analysis.record(slot: slot, tailName: tailName, context: ctx)
        }
        return analysis
    }

    private struct SlotContext {
        let familyAssoc: [String]
        let singleSlot: Bool
        let directFieldTokens: Set<String>
        let access: String

        init(caseInfo: GADTCaseInfo, generation: GADTGeneration) {
            familyAssoc = generation.familyAssoc
            singleSlot = caseInfo.inductiveSlots.count == 1
            directFieldTokens = Set(
                caseInfo.params.filter { $0.inductiveIndices == nil }.flatMap(\.typeIdentifierTokens)
            )
            access = generation.access
        }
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

private extension [String] {
    /// The stored-property source lines for a generated case struct, in written order. The property
    /// named by `settableField` is emitted as a `var` so the case struct satisfies the writable
    /// `.borrowed` role's `var … { get set }` requirement (Plan 3.1 D6); every other stays a `let`.
    init(gadtStoredProperties caseInfo: GADTCaseInfo, access: String, tailNames: [String], settableField: String?) {
        self = caseInfo.gadtPropertyNameTypes(tailNames: tailNames)
            .map { "    \(access)\($0.name == settableField ? "var" : "let") \($0.name): \($0.type)" }
    }
}
