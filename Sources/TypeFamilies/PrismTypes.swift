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
/// | `LensTypes`  | `KeyPath<Predecessor, Value>`     | product (struct) |
/// | `PrismTypes` | `CaseKeyPath<Predecessor, Value>` | sum (enum)       |
///
/// ### `components` and the path algebra
///
/// Because `CaseKeyPath<Root, Value>` is a `KeyPath<Case<Root>, Case<Value>>`,
/// it IS an `AnyKeyPath`. This means prism steps can sit in the same
/// `components: [AnyKeyPath]` array as lens steps, and the path-algebra
/// operators (`>=~`, `<=~`, etc.) are applicable uniformly.
///
/// ### Hand-written vs macro-generated
///
/// Plan 1 uses hand-written conformances. Plan 2 introduces the `@Prism` macro
/// that synthesises `CasePathable` and `PrismTypes` from an enum annotation.
///
/// - SeeAlso: ``LensTypes``, ``CasePathable``, ``OpticPathTypes``
public protocol PrismTypes: OpticPathTypes {
    /// Single incremental CaseKeyPath from the parent's Value to this node's Value.
    static var caseStep: CaseKeyPath<Predecessor, Value> { get }
    /// Accumulated components from Root to Value, each erased to AnyKeyPath.
    /// Each entry is either a `KeyPath` (lens step) or a `CaseKeyPath` (prism step).
    static var components: [AnyKeyPath] { get }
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
