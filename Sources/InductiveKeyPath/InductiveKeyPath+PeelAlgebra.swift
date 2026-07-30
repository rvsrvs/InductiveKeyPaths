import TypeFamilies

// MARK: - Array-free structural path algebra over the peel primitive

//
// `@GADT` emits the peel primitive — `_firstComponent`/`_dropFirstThen`/`_checkPrefix` — onto the
// generated `InductiveKeyPath.Induction` and each case struct (Plan
// `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk`, D2), because the linear
// path families carry a `name` component per case and a single recursive tail. `_dropFirstThen` hands
// the *concrete* remainder of a path to a generic continuation (no `any`, no heap); `_checkPrefix`
// recurses through it to decide the superpath (prefix) relation without materialising a `[String]`
// array, cut-eliminating the identity marker `"self"` on either operand exactly as `componentKeyPaths`
// does. This file adds the same-family `isSuperpath`/`isSubpath` entry points over that walk.

public extension InductiveKeyPath.Induction {
    /// Structural superpath test: `self`'s cut-eliminated components form an initial prefix of
    /// `other`'s, computed by peeling through the generated `_checkPrefix` with no `[String]`
    /// materialisation. This is the same-family reimplementation of the `componentKeyPaths`-based
    /// `isSuperpath` (`TypeFamilies/ComponentPathReflecting`) over the erased walk; cross-family and
    /// existential comparison keep riding the shared `componentKeyPaths` bound.
    func isSuperpath(of other: some InductiveKeyPath.Induction) -> Bool {
        _checkPrefix(against: other, depth: 0)
    }

    /// Structural subpath test: the inverse relation, `other` is a superpath of `self`.
    func isSubpath(of other: some InductiveKeyPath.Induction) -> Bool {
        other._checkPrefix(against: self, depth: 0)
    }
}
