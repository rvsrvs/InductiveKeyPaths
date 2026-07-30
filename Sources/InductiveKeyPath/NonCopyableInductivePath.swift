import TypeFamilies

// MARK: - NonCopyableInductivePath

/// The shared borrowing-comparison bound the three non-copyable optic siblings all conform to
/// (Plan 3.7 D2).
///
/// A `~Copyable` optic cannot be `Hashable`/`Equatable` or stored in a `Set`/`Dictionary`, but the
/// library's defining capability is **path inspection** over the cut-eliminated
/// ``TypeFamilies/ComponentPathReflecting`` normal form — a `[String]` computed by *borrowing* the
/// path, not by owning it. This protocol exposes exactly that normal form through a `borrowing`
/// getter, so a heterogeneous borrowing comparison (Plan 3.7 Phase 4's `~=` / prefix ordering) can
/// quantify over all three variants without copying either chain.
///
/// It is `~Copyable & ~Escapable` so a `~Copyable` conformer is admitted; suppressing the two
/// abilities *permits* the non-copyable siblings without forbidding a `Copyable & Escapable`
/// conformer. This is an additional, comparison-only refinement — the per-family
/// ``BorrowedWitnessProviding`` base is unchanged and this protocol does **not** re-enter the
/// Copyable erased-carrier walk the Plan 3.1 D3 split-base fallback avoids.
public protocol NonCopyableInductivePath: ~Copyable & ~Escapable {
    #if !EMBEDDED_SWIFT
        /// Property names in root-to-value order; identity hops (`\.self`) are cut-eliminated.
        ///
        /// A `borrowing` getter: reading the normal form borrows the path and never copies the chain.
        /// Gated `#if !EMBEDDED_SWIFT` (Plan
        /// `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk`, D3): the borrowed
        /// families keep the `[String]` borrowing algebra (a plan Non-Goal excludes them from the peel
        /// walk), and that normal form is heap-backed.
        var componentKeyPaths: [String] {
            borrowing get
        }
    #endif
}

// MARK: - Borrowing path algebra (Plan 3.7 Phase 4)

//
// Borrowing-receiver counterparts to the shipping families' `componentKeyPaths` algebra
// (`Sources/KeyPathAlgebra/InductiveKeyPath+ExtensionalEquality.swift` /
// `…+Comparable.swift`). Each spelling takes `borrowing` operands so a `~Copyable` optic is
// compared without copying either chain — the whole point of the non-copyable siblings. The
// comparison rides on the shared ``NonCopyableInductivePath`` bound (defined Phase 1, conformed by
// all three variants), so a single set of spellings covers the read-only, prism, and writable
// variants and cross-variant comparison alike.
//
// Step 1 of the phase attempts the operator sugar (`static func ~=` and the prefix operators) over
// `borrowing` operands; the gate (Step 2) falls back to named methods only if the operator forms are
// rejected. Here the operator forms typecheck: a `static func` over a `borrowing self` on a
// `~Copyable & ~Escapable` protocol is accepted, so both the operators and the named methods ship,
// and OQ1 resolves to the operator-forms-hold branch. The named methods
// (`borrowingMatches(_:)` / `isBorrowingSubpath(of:)` / `isBorrowingSuperpath(of:)`) carry the
// semantics; the operators forward to them so the two surfaces never diverge.
//

#if !EMBEDDED_SWIFT
    public extension NonCopyableInductivePath where Self: ~Copyable & ~Escapable {
        /// Extensional equality: `true` when both paths have the same cut-eliminated component sequence.
        /// The borrowing counterpart of the shipping families' `~=`; agrees with it on identical paths.
        borrowing func borrowingMatches(
            _ other: borrowing some NonCopyableInductivePath & ~Copyable & ~Escapable
        ) -> Bool {
            componentKeyPaths == other.componentKeyPaths
        }

        /// `true` when this path's components are a *prefix* of `other`'s — i.e. `self` is a *super*path of
        /// `other`. Matches the shipping `isSuperpath(of:)` semantics over `componentKeyPaths` exactly: the
        /// shorter (prefix) path is the superpath of the longer one it prefixes.
        borrowing func isBorrowingSuperpath(
            of other: borrowing some NonCopyableInductivePath & ~Copyable & ~Escapable
        ) -> Bool {
            let mine = componentKeyPaths
            let theirs = other.componentKeyPaths
            guard mine.count <= theirs.count else { return false }
            return zip(mine, theirs).allSatisfy { $0 == $1 }
        }

        /// `true` when `other`'s components are a *prefix* of this path's — i.e. `self` is a *sub*path of
        /// `other`. The inverse relation: `self.isBorrowingSubpath(of: other)` iff
        /// `other.isBorrowingSuperpath(of: self)`, matching the shipping `isSubpath(of:)` semantics.
        borrowing func isBorrowingSubpath(
            of other: borrowing some NonCopyableInductivePath & ~Copyable & ~Escapable
        ) -> Bool {
            let mine = componentKeyPaths
            let theirs = other.componentKeyPaths
            guard theirs.count <= mine.count else { return false }
            return zip(theirs, mine).allSatisfy { $0 == $1 }
        }
    }

    infix operator >=~: ComparisonPrecedence
    infix operator <=~: ComparisonPrecedence
    infix operator >~: ComparisonPrecedence
    infix operator <~: ComparisonPrecedence

    public extension NonCopyableInductivePath where Self: ~Copyable & ~Escapable {
        /// Extensional match over `borrowing` operands — the operator sugar for ``borrowingMatches(_:)``.
        static func ~=(
            lhs: borrowing Self,
            rhs: borrowing some NonCopyableInductivePath & ~Copyable & ~Escapable
        ) -> Bool {
            lhs.borrowingMatches(rhs)
        }

        /// `self` is a superpath of `rhs` (`self`'s components prefix `rhs`'s) — the operator sugar for
        /// ``isBorrowingSuperpath(of:)``.
        static func >=~(
            lhs: borrowing Self,
            rhs: borrowing some NonCopyableInductivePath & ~Copyable & ~Escapable
        ) -> Bool {
            lhs.isBorrowingSuperpath(of: rhs)
        }

        /// `self` is a subpath of `rhs` (`rhs`'s components prefix `self`'s) — the operator sugar for
        /// ``isBorrowingSubpath(of:)``.
        static func <=~(
            lhs: borrowing Self,
            rhs: borrowing some NonCopyableInductivePath & ~Copyable & ~Escapable
        ) -> Bool {
            lhs.isBorrowingSubpath(of: rhs)
        }

        /// Strict superpath: `self` is a superpath of `rhs` and the two differ.
        static func >~(
            lhs: borrowing Self,
            rhs: borrowing some NonCopyableInductivePath & ~Copyable & ~Escapable
        ) -> Bool {
            lhs.isBorrowingSuperpath(of: rhs) && !lhs.borrowingMatches(rhs)
        }

        /// Strict subpath: `self` is a subpath of `rhs` and the two differ.
        static func <~(
            lhs: borrowing Self,
            rhs: borrowing some NonCopyableInductivePath & ~Copyable & ~Escapable
        ) -> Bool {
            lhs.isBorrowingSubpath(of: rhs) && !lhs.borrowingMatches(rhs)
        }
    }
#endif
