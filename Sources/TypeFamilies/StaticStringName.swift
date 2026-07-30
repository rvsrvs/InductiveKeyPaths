// MARK: - StaticString component-name comparison

//
// Component names in the six `@GADT` families are stored as `StaticString`, not `String`, so a
// constructed path allocates no heap for its component labels (Plan
// `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk`, D3). `StaticString` is a
// zero-heap compile-time literal, but the standard library gives it no content `Equatable`: `==` on
// two `StaticString`s does not exist. The peel algebra and the value-semantics conformances compare
// names (`name == "self"`, `lhs.name == rhs.name`), so this file supplies that comparison as a
// heap-free UTF8-buffer equality, defined once and shared across every family.

/// `StaticString` carries no stdlib `Equatable`/`Hashable`, but a `@GADT` family stores `name` as a
/// `StaticString` and its generated case structs are `Equatable`/`Hashable` (the `Induction` bound
/// refines both). This retroactive conformance supplies content equality and hashing over the UTF8
/// buffer with no heap allocation, so `Equatable`/`Hashable` synthesis — and the existing
/// `lhs.name == rhs.name` / `name == "self"` comparison sites — all resolve once `name` is a
/// `StaticString`.
extension StaticString: @retroactive Equatable {
    /// Content equality, compared over the UTF8 code-unit buffers with no heap allocation.
    public static func ==(lhs: StaticString, rhs: StaticString) -> Bool {
        lhs.withNameUTF8 { l in
            rhs.withNameUTF8 { r in
                l.count == r.count && l.elementsEqual(r)
            }
        }
    }
}

extension StaticString: @retroactive Hashable {
    /// Hashes the UTF8 code units, consistent with the content `==` above; heap-free.
    public func hash(into hasher: inout Hasher) {
        withNameUTF8 { buffer in
            for unit in buffer {
                hasher.combine(unit)
            }
        }
    }
}

public extension StaticString {
    /// Scoped access to this name's UTF8 code units as a buffer, normalising the single-scalar
    /// representation to a transient one-byte-per-scalar-unit buffer. Heap-free.
    func withNameUTF8<R>(_ body: (UnsafeBufferPointer<UInt8>) -> R) -> R {
        if hasPointerRepresentation {
            return withUTF8Buffer(body)
        }
        var scalar = unicodeScalar.value
        return withUnsafeBytes(of: &scalar) { raw in
            body(raw.bindMemory(to: UInt8.self))
        }
    }

    /// Combine this name into a `Hasher` over its UTF8 code units, so a `StaticString`-named case
    /// participates in `Hashable` without a `String` allocation. Forwards to the `Hashable`
    /// conformance above; kept as a named entry point for the hand-written `hash(into:)` witnesses.
    func hashName(into hasher: inout Hasher) {
        hash(into: &hasher)
    }

    #if !EMBEDDED_SWIFT
        /// This name as a `String`, for the `[String]` `componentKeyPaths` normal form. Gated
        /// `#if !EMBEDDED_SWIFT`: the embedded path rides the structural `StaticString` peel algebra and
        /// never materialises a `[String]` (Plan D3).
        var nameString: String {
            description
        }
    #endif
}
