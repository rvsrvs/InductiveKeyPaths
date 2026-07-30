import InductiveKeyPath
import TypeFamilies

// The whole extensional-equality/partial-order surface rides the `[String]` `componentKeyPaths`
// normal form, so it is gated `#if !EMBEDDED_SWIFT` (Plan
// `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk`, D3). The embedded path uses
// the structural `StaticString` peel algebra (`isSuperpath`/`isSubpath` in the family
// `+PeelAlgebra.swift` files).
#if !EMBEDDED_SWIFT

    // MARK: - Extensional match (~=)

    /// ~= is extensional equality: true when both paths have the same cut-eliminated
    /// component sequence, regardless of structural representation or intermediate type.
    ///
    /// The algebra rides on ``ComponentPathReflecting`` — the shared bound both key-path families refine
    /// (Plan 3 D4) — so these spellings cover the read-only and writable families and cross-family
    /// comparison alike.
    ///
    /// Two overloads cover the two cases:
    ///
    ///   same-type free function: for path1 ~= path2 where both have the same concrete type.
    ///     The concrete GADT structs (InductiveKeyPath.Leaf/Branch, InductiveWritableKeyPath.Leaf/Branch)
    ///     are `Equatable`, so `E: ComponentPathReflecting & Equatable` is strictly more specific than the
    ///     stdlib `~=<T: Equatable>` and wins for the same-type case.
    ///
    ///   cross-type free function: for path1 ~= path3 where lhs and rhs have different concrete types.
    ///     The stdlib ~=<T> cannot unify across different types, so only this free function applies.
    ///
    /// Same Root and Value are required — different destinations are never extensionally equivalent.
    public extension ComponentPathReflecting {
        static func ~=(lhs: Self, rhs: some ComponentPathReflecting<Root, Value>) -> Bool {
            lhs.componentKeyPaths == rhs.componentKeyPaths
        }
    }

    /// Same-type overload constrained to `Equatable` so it out-ranks the stdlib `~=<T: Equatable>` for
    /// two operands of one concrete GADT type; the concrete case structs are all `Equatable`.
    public func ~= <Root, Value, E: ComponentPathReflecting & Equatable>(
        lhs: E,
        rhs: E
    ) -> Bool where E.Root == Root, E.Value == Value {
        lhs.componentKeyPaths == rhs.componentKeyPaths
    }

    /// Cross-type overload: lhs and rhs are different concrete types with the same Root and Value.
    /// Also handles existential operands via SE-0352 implicit opening — #inductive declares
    /// `-> any InductiveKeyPathElement<Root,Value>`, so macro-produced paths are existentials
    /// that the same-E overload above cannot accept.
    public func ~= <Root, Value>(
        lhs: some ComponentPathReflecting<Root, Value>,
        rhs: some ComponentPathReflecting<Root, Value>
    ) -> Bool {
        lhs.componentKeyPaths == rhs.componentKeyPaths
    }

    // MARK: - Extensional partial order (>=~, <=~, >~, <~)

    // Extensional counterparts to the intensional >=, <=, >, < protocol extension methods.
    // As free functions with both operands generic, both sides can have any concrete
    // ComponentPathReflecting type (cross-type), and unlike ~= the Value types can differ
    // (a superpath leads to a different destination than its subpath).
    // Same Root constraint is preserved — prefix comparison across unrelated
    // root types is not meaningful.
    infix operator >=~: ComparisonPrecedence
    infix operator <=~: ComparisonPrecedence
    infix operator >~: ComparisonPrecedence
    infix operator <~: ComparisonPrecedence

    public func >=~ <Root>(
        lhs: some ComponentPathReflecting<Root, some Any>,
        rhs: some ComponentPathReflecting<Root, some Any>
    ) -> Bool {
        lhs.isSuperpath(of: rhs)
    }

    public func <=~ <Root>(
        lhs: some ComponentPathReflecting<Root, some Any>,
        rhs: some ComponentPathReflecting<Root, some Any>
    ) -> Bool {
        rhs.isSuperpath(of: lhs)
    }

    public func >~ <Root>(
        lhs: some ComponentPathReflecting<Root, some Any>,
        rhs: some ComponentPathReflecting<Root, some Any>
    ) -> Bool {
        lhs.isSuperpath(of: rhs) && !rhs.isSuperpath(of: lhs)
    }

    public func <~ <Root>(
        lhs: some ComponentPathReflecting<Root, some Any>,
        rhs: some ComponentPathReflecting<Root, some Any>
    ) -> Bool {
        rhs.isSuperpath(of: lhs) && !lhs.isSuperpath(of: rhs)
    }

#endif
