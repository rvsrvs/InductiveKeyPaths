import InductiveKeyPathSyntax
import SwiftSyntax

// MARK: - Peel primitive generation

//
// The `_firstComponent`/`_dropFirstThen`/`_checkPrefix` peel — the existential-free demand-driven
// erased walk and its `Array`-free path algebra (Plan
// `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk`, D2). `GADTGeneration`
// splices these onto the generated `Induction` protocol (`inductionPeelRequirements`) and each case
// struct (`peelImplementation`) when, and only when, ``emitsPeel`` holds.

extension GADTGeneration {
    /// Whether this family gets the peel primitive.
    ///
    /// The peel is meaningful only for the *linear* path families: Copyable (not `.borrowed`, which
    /// keep the borrowed-witness walk — this plan's Non-Goals), every case single-tail-or-less (no
    /// multi-recursive `Tree`), and every case carrying a `name:` component (so `_firstComponent` has
    /// a head to read — excludes the name-less `Chain`/`Route` shapes). The three shipping key-path /
    /// case-path families satisfy all three; every other `@GADT` shape is excluded and unchanged.
    var emitsPeel: Bool {
        guard !borrowedWitness else { return false }
        guard cases.allSatisfy({ $0.kind != .multiRecursive }) else { return false }
        return cases.allSatisfy { caseInfo in
            caseInfo.params.contains { $0.inductiveIndices == nil && $0.label == "name" }
        }
    }

    /// The stored property name of a case's single `Inductive` slot (its recursive tail field), e.g.
    /// `"tail"`. `nil` for a leaf case (no inductive slot). Used to emit the `_dropFirstThen` body.
    func tailFieldName(for caseInfo: GADTCaseInfo) -> String? {
        let shape = GADTStructShape(caseInfo: caseInfo, generation: self)
        let pairs = caseInfo.gadtPropertyNameTypes(tailNames: shape.tailParamNames)
        guard let tailType = shape.tailParamNames.first else { return nil }
        return pairs.first { $0.type == tailType }?.name
    }

    /// The `_firstComponent`/`_dropFirstThen`/`_checkPrefix` requirement lines the generated
    /// `Induction` declares for a linear path family. `DropFirst` is the concrete type each case
    /// exposes after peeling one hop (a `Leaf`'s `Self`, a `Branch`'s recursive `Tail`), constrained
    /// to the family bound so the walk stays existential-free and heap-free; `_checkPrefix` decides
    /// the superpath (prefix) relation by structural recursion with no `[String]` materialisation.
    var inductionPeelRequirements: String {
        """
            /// The concrete type this path exposes after peeling one hop: a `Leaf`'s own `Self`, a
            /// `Branch`'s recursive `Tail`. Constrained to the family bound so the erased walk stays
            /// existential-free and heap-free — no `any`, no boxing.
            associatedtype DropFirst: \(namespace).Induction
            /// The head component's stored name — the label of this path's first hop. A zero-heap
            /// `StaticString`; the identity marker `"self"` is cut-eliminated by the algebra.
            var _firstComponent: StaticString {
                get
            }
            /// Hands the *concrete* remainder of this path (its ``DropFirst``) to `body`, peeling one
            /// hop with no existential and no heap. The demand-driven step of the erased walk; the
            /// coalgebra step a future coinductive `unfold` reuses.
            func _dropFirstThen<R>(_ body: (DropFirst) -> R) -> R
            /// Decides the superpath (prefix) relation against `other` by structural recursion through
            /// ``_dropFirstThen``, with no `[String]` materialisation. `depth` tracks the recursion for
            /// the prefix accounting.
            func _checkPrefix(against other: some \(namespace).Induction, depth: Int) -> Bool
        """
    }

    /// The per-case peel implementation spliced into a linear path family's generated struct:
    /// `DropFirst`/`_firstComponent`/`_dropFirstThen`/`_checkPrefix`. A leaf is its own terminal
    /// (`DropFirst = Self`, `_dropFirstThen` re-hands `self`) with a length-≤1 prefix check; a branch
    /// peels to its concrete `Tail` field and recurses. The identity marker `"self"` is cut-eliminated
    /// on either operand, exactly as `componentKeyPaths` does.
    // swiftlint:disable:next function_body_length
    func peelImplementation(for caseInfo: GADTCaseInfo) -> String {
        let shape = GADTStructShape(caseInfo: caseInfo, generation: self)
        if caseInfo.kind == .leaf {
            return """
                \(access)typealias DropFirst = Self
                \(access)var _firstComponent: StaticString { name }
                \(access)func _dropFirstThen<R>(_ body: (Self) -> R) -> R {
                    body(self)
                }
                \(access)func _checkPrefix(against other: some \(namespace).Induction, depth: Int) -> Bool {
                    if name == "self" {
                        return true
                    }
                    switch other.match {
                        case .leaf:
                            return other._firstComponent == name
                        case .branch:
                            if other._firstComponent == "self" {
                                return other._dropFirstThen {
                                    self._checkPrefix(against: $0, depth: depth)
                                }
                            }
                            return other._firstComponent == name
                    }
                }
            """
        }
        let tailParam = shape.tailParamNames.first ?? "Tail"
        let tailField = tailFieldName(for: caseInfo) ?? "tail"
        return """
            \(access)typealias DropFirst = \(tailParam)
            \(access)var _firstComponent: StaticString { name }
            \(access)func _dropFirstThen<R>(_ body: (\(tailParam)) -> R) -> R {
                body(\(tailField))
            }
            \(access)func _checkPrefix(against other: some \(namespace).Induction, depth: Int) -> Bool {
                if name == "self" {
                    return \(tailField)._checkPrefix(against: other, depth: depth)
                }
                switch other.match {
                    case .leaf:
                        return false
                    case .branch:
                        if other._firstComponent == "self" {
                            return other._dropFirstThen {
                                self._checkPrefix(against: $0, depth: depth)
                            }
                        }
                        guard other._firstComponent == name else {
                            return false
                        }
                        return other._dropFirstThen {
                            \(tailField)._checkPrefix(against: $0, depth: depth + 1)
                        }
                }
            }
        """
    }
}
