import InductiveKeyPath
import TypeFamilies

// MARK: - isSuperpath/isSubpath protocol extension defaults

// These extensions add `isSuperpath`/`isSubpath` as protocol-level defaults on the three
// operations protocols, using `HopSequence.isPrefixOf` for zero-heap O(path depth) comparison.
// The `other` parameter is constrained to the same operations protocol family so the defaults
// encode same-family prefix comparison.
//
// Phase 5 removes `ComponentPathReflecting` entirely; cross-family comparison goes through
// `components.isPrefixOf(other.components)` directly (both expose `var components: Components`).

// MARK: KeyPathOperations defaults

public extension KeyPathOperations {
    /// Returns true iff `self`'s hop-ID sequence is a prefix of `other`'s hop-ID sequence,
    /// meaning `self` is an ancestor path of `other` within the same read-only key-path family.
    func isSuperpath<Other: KeyPathOperations>(of other: Other) -> Bool where Other.Root == Root {
        components.isPrefixOf(other.components)
    }

    /// Returns true iff `other`'s hop-ID sequence is a prefix of `self`'s, i.e.
    /// `self` is a descendant path of `other` within the same read-only key-path family.
    func isSubpath<Other: KeyPathOperations>(of other: Other) -> Bool where Other.Root == Root {
        other.isSuperpath(of: self)
    }
}

// MARK: WritableKeyPathOperations defaults

public extension WritableKeyPathOperations {
    /// Returns true iff `self`'s hop-ID sequence is a prefix of `other`'s hop-ID sequence,
    /// meaning `self` is an ancestor path of `other` within the same writable key-path family.
    func isSuperpath<Other: WritableKeyPathOperations>(of other: Other) -> Bool where Other.Root == Root {
        components.isPrefixOf(other.components)
    }

    /// Returns true iff `other`'s hop-ID sequence is a prefix of `self`'s, i.e.
    /// `self` is a descendant path of `other` within the same writable key-path family.
    func isSubpath<Other: WritableKeyPathOperations>(of other: Other) -> Bool where Other.Root == Root {
        other.isSuperpath(of: self)
    }
}

// MARK: - Cross-family isSuperpath/isSubpath

// Both `KeyPathOperations` and `WritableKeyPathOperations` expose `var components: Components`
// where `Components: HopSequence`. Cross-family prefix comparison uses `isPrefixOf` directly
// since there is no shared bound after `ComponentPathReflecting` is removed.

public extension KeyPathOperations {
    /// Returns true iff `self`'s hop-ID sequence is a prefix of the writable path's hop-ID sequence.
    func isSuperpath<Other: WritableKeyPathOperations>(of other: Other) -> Bool where Other.Root == Root {
        components.isPrefixOf(other.components)
    }

    /// Returns true iff the writable path's hop-ID sequence is a prefix of `self`'s.
    func isSubpath<Other: WritableKeyPathOperations>(of other: Other) -> Bool where Other.Root == Root {
        other.components.isPrefixOf(components)
    }
}

public extension WritableKeyPathOperations {
    /// Returns true iff `self`'s hop-ID sequence is a prefix of the read-only path's hop-ID sequence.
    func isSuperpath<Other: KeyPathOperations>(of other: Other) -> Bool where Other.Root == Root {
        components.isPrefixOf(other.components)
    }

    /// Returns true iff the read-only path's hop-ID sequence is a prefix of `self`'s.
    func isSubpath<Other: KeyPathOperations>(of other: Other) -> Bool where Other.Root == Root {
        other.components.isPrefixOf(components)
    }
}

// MARK: - Extensional equality and partial-order operators

// Unconditional operator declarations (previously inside #if !EMBEDDED_SWIFT in
// InductiveKeyPath+ExtensionalEquality.swift; Phase 5 removes that file).
infix operator >=~: ComparisonPrecedence
infix operator <=~: ComparisonPrecedence
infix operator >~: ComparisonPrecedence
infix operator <~: ComparisonPrecedence

// MARK: ~= extensional equality on KeyPathOperations

public extension KeyPathOperations {
    /// Extensional equality: `self ~= other` iff both paths encode the same morphism
    /// (identical hop-ID sequence), regardless of structural representation.
    static func ~=(lhs: Self, rhs: some KeyPathOperations<Root, Value>) -> Bool {
        lhs.components.isPrefixOf(rhs.components) && rhs.components.isPrefixOf(lhs.components)
    }
}

// MARK: ~= extensional equality on WritableKeyPathOperations

public extension WritableKeyPathOperations {
    /// Extensional equality: `self ~= other` iff both paths encode the same morphism
    /// (identical hop-ID sequence), regardless of structural representation.
    static func ~=(lhs: Self, rhs: some WritableKeyPathOperations<Root, Value>) -> Bool {
        lhs.components.isPrefixOf(rhs.components) && rhs.components.isPrefixOf(lhs.components)
    }
}

// MARK: Partial-order free functions for KeyPathOperations

/// Superpath (prefix) relation: `lhs >=~ rhs` iff `lhs`'s component sequence is a prefix of `rhs`'s.
public func >=~ <Root>(
    lhs: some KeyPathOperations<Root, some Any>,
    rhs: some KeyPathOperations<Root, some Any>
) -> Bool {
    lhs.isSuperpath(of: rhs)
}

/// Subpath (extension) relation: `lhs <=~ rhs` iff `rhs`'s component sequence is a prefix of `lhs`'s.
public func <=~ <Root>(
    lhs: some KeyPathOperations<Root, some Any>,
    rhs: some KeyPathOperations<Root, some Any>
) -> Bool {
    rhs.isSuperpath(of: lhs)
}

/// Strict superpath: `lhs >~ rhs` iff `lhs` is a prefix of `rhs` and they are not equal.
public func >~ <Root>(
    lhs: some KeyPathOperations<Root, some Any>,
    rhs: some KeyPathOperations<Root, some Any>
) -> Bool {
    lhs.isSuperpath(of: rhs) && !rhs.isSuperpath(of: lhs)
}

/// Strict subpath: `lhs <~ rhs` iff `rhs` is a prefix of `lhs` and they are not equal.
public func <~ <Root>(
    lhs: some KeyPathOperations<Root, some Any>,
    rhs: some KeyPathOperations<Root, some Any>
) -> Bool {
    rhs.isSuperpath(of: lhs) && !lhs.isSuperpath(of: rhs)
}

// MARK: Partial-order free functions for WritableKeyPathOperations

/// Superpath (prefix) relation for the writable family.
public func >=~ <Root>(
    lhs: some WritableKeyPathOperations<Root, some Any>,
    rhs: some WritableKeyPathOperations<Root, some Any>
) -> Bool {
    lhs.isSuperpath(of: rhs)
}

/// Subpath (extension) relation for the writable family.
public func <=~ <Root>(
    lhs: some WritableKeyPathOperations<Root, some Any>,
    rhs: some WritableKeyPathOperations<Root, some Any>
) -> Bool {
    rhs.isSuperpath(of: lhs)
}

/// Strict superpath for the writable family.
public func >~ <Root>(
    lhs: some WritableKeyPathOperations<Root, some Any>,
    rhs: some WritableKeyPathOperations<Root, some Any>
) -> Bool {
    lhs.isSuperpath(of: rhs) && !rhs.isSuperpath(of: lhs)
}

/// Strict subpath for the writable family.
public func <~ <Root>(
    lhs: some WritableKeyPathOperations<Root, some Any>,
    rhs: some WritableKeyPathOperations<Root, some Any>
) -> Bool {
    rhs.isSuperpath(of: lhs) && !lhs.isSuperpath(of: rhs)
}

// MARK: Cross-family extensional equality and partial-order operators

// KeyPathOperations and WritableKeyPathOperations share the same hop-ID structure; these
// overloads enable cross-family comparison using `components.isPrefixOf` directly.

/// Cross-family extensional equality: a read-only and writable path are equal iff they encode
/// the same hop-ID sequence (same morphism, regardless of mutability).
public func ~= <Root, Value>(
    lhs: some KeyPathOperations<Root, Value>,
    rhs: some WritableKeyPathOperations<Root, Value>
) -> Bool {
    lhs.components.isPrefixOf(rhs.components) && rhs.components.isPrefixOf(lhs.components)
}

/// Cross-family extensional equality: writable lhs and read-only rhs.
public func ~= <Root, Value>(
    lhs: some WritableKeyPathOperations<Root, Value>,
    rhs: some KeyPathOperations<Root, Value>
) -> Bool {
    lhs.components.isPrefixOf(rhs.components) && rhs.components.isPrefixOf(lhs.components)
}

/// Cross-family superpath: read-only `lhs` is a prefix of writable `rhs`.
public func >=~ <Root>(
    lhs: some KeyPathOperations<Root, some Any>,
    rhs: some WritableKeyPathOperations<Root, some Any>
) -> Bool {
    lhs.isSuperpath(of: rhs)
}

/// Cross-family superpath: writable `lhs` is a prefix of read-only `rhs`.
public func >=~ <Root>(
    lhs: some WritableKeyPathOperations<Root, some Any>,
    rhs: some KeyPathOperations<Root, some Any>
) -> Bool {
    lhs.isSuperpath(of: rhs)
}

/// Cross-family subpath: read-only `lhs` is an extension of writable `rhs`.
public func <=~ <Root>(
    lhs: some KeyPathOperations<Root, some Any>,
    rhs: some WritableKeyPathOperations<Root, some Any>
) -> Bool {
    rhs.isSuperpath(of: lhs)
}

/// Cross-family subpath: writable `lhs` is an extension of read-only `rhs`.
public func <=~ <Root>(
    lhs: some WritableKeyPathOperations<Root, some Any>,
    rhs: some KeyPathOperations<Root, some Any>
) -> Bool {
    rhs.isSuperpath(of: lhs)
}
