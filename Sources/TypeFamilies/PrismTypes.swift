//
//  PrismTypes.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 7/8/26.
//

/// An optic path node focusing on one case of a sum type (enum).
///
/// `PrismTypes` is a sibling of ``LensTypes`` in the optic hierarchy.
/// Both extend ``OpticPathTypes`` with a step and a components array.
/// The distinction is the step type:
///
/// | Protocol | Step type | Source structure |
/// |---|---|---|
/// | `LensTypes`  | `KeyPath<Predecessor, Value>`  | product (struct) |
/// | `PrismTypes` | `CasePath<Predecessor, Value>` | sum (enum)       |
///
/// ### `components` and the path algebra
///
/// The `components: [String]` array holds the accumulated case names from
/// Root to Value, enabling the same prefix-comparison algebra as `LensTypes`.
///
/// ### Hand-written vs macro-generated
///
/// Plan 1 uses hand-written conformances. Plan 2 introduces the `@Prism` macro
/// that synthesises `CasePathable` and `PrismTypes` from an enum annotation.
///
/// - SeeAlso: ``LensTypes``, ``CasePathable``, ``OpticPathTypes``
public protocol PrismTypes: OpticPathTypes {
    /// Single incremental CasePath from the parent's Value to this node's Value.
    static var caseStep: CasePath<Predecessor, Value> { get }
    /// Accumulated component names from Root to Value.
    /// Each entry is the case name of that prism step.
    static var components: [String] { get }
}

public extension PrismTypes {
    /// Attempts to extract the focused value from a Predecessor value.
    /// Returns nil if the enum value is a different case.
    static func extract(from root: Predecessor) -> Value? {
        Case<Value>(caseStep)._extract(from: root)
    }

    /// Embeds a Value into a Predecessor by constructing the enum case.
    /// Always succeeds.
    static func embed(_ value: Value) -> Predecessor {
        // swiftlint:disable:next force_cast
        Case<Value>(caseStep)._embed(value) as! Predecessor
    }

    /// Returns the `AnyCasePath` corresponding to this prism step.
    static var anyCasePath: AnyCasePath<Predecessor, Value> {
        let box = Case<Value>(caseStep)
        return AnyCasePath(
            embed: { @Sendable value in
                // swiftlint:disable:next force_cast
                box._embed(value) as! Predecessor
            },
            extract: { @Sendable root in box._extract(from: root) }
        )
    }
}
