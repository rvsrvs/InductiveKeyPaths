import TypeFamilies

// MARK: - Array-free structural path algebra over the peel primitive

//
// `@GADT` emits the peel primitive — `_firstComponent`/`_dropFirstThen`/`_checkPrefix` — onto the
// generated `InductiveWritableKeyPath.Induction` and each case struct (Plan
// `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk`, D2); see the read-only
// `InductiveKeyPath+PeelAlgebra.swift` for the full rationale. This file adds the same-family
// `isSuperpath`/`isSubpath` entry points over that Array-free structural walk.

public extension InductiveWritableKeyPath.Induction {
    /// Structural superpath test: `self`'s cut-eliminated components form an initial prefix of
    /// `other`'s, computed by peeling through the generated `_checkPrefix` with no `[String]`
    /// materialisation. This is the same-family reimplementation of the `componentKeyPaths`-based
    /// `isSuperpath` (`TypeFamilies/ComponentPathReflecting`) over the erased walk; cross-family and
    /// existential comparison keep riding the shared `componentKeyPaths` bound.
    func isSuperpath(of other: some InductiveWritableKeyPath.Induction) -> Bool {
        _checkPrefix(against: other, depth: 0)
    }

    /// Structural subpath test: the inverse relation, `other` is a superpath of `self`.
    func isSubpath(of other: some InductiveWritableKeyPath.Induction) -> Bool {
        other._checkPrefix(against: self, depth: 0)
    }
}
