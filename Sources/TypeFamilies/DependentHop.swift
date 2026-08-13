// DependentHop — macro-expansion implementation detail.
//
// These protocols are public because `#inductive` and `#inductiveWritable` expand into the
// caller's module, which is different from TypeFamilies. They are NOT intended as
// user-facing protocols. The _H0…_H{N-1} structs that conform to them are closure-local
// and never escape the expanded expression.
//
// `nonisolated(unsafe) static let value` is approved for macro-internal IIFE struct bodies.
// `KeyPath` is a reference type; storing it in a `static let` under Swift 6 strict
// concurrency requires `nonisolated(unsafe)`. The value is assigned once at struct
// declaration time and never mutated; the conforming structs are closure-local and never
// stored or shared across threads. `@unchecked Sendable` is safe for the same reason.

/// Protocol enabling type-checker-driven hop chaining in `#inductive` macro expansions.
///
/// Conforming local structs expose the `KeyPath`'s `Value` as an associated type,
/// letting subsequent hops reference `_H{n}.Value` without the macro naming the
/// intermediate type at expansion time. `hopID` is a non-requirement extension
/// property (`PathHopID(value)`), so every conformer shares Swift's per-property
/// key-path interning with no override hook.
///
/// - Note: macro-internal protocol — not intended for direct use by library clients.
public protocol DependentHop<Root, Value> {
    associatedtype Root
    associatedtype Value
    static var value: KeyPath<Root, Value> { get }
}

public extension DependentHop {
    /// Per-property hop identity derived from Swift's interned `KeyPath` object.
    ///
    /// Not a protocol requirement — every conformer shares this derivation.
    static var hopID: PathHopID {
        PathHopID(value)
    }
}

/// `WritableKeyPath` variant used by `#inductiveWritable` macro expansions.
///
/// Identical semantics to `DependentHop` — `hopID` is a non-requirement extension
/// property defaulting to `PathHopID(value)`. Because `WritableKeyPath` is a subclass
/// of `KeyPath` and Swift interns key path literals per property, the same underlying
/// object is returned regardless of whether a site stores the path as `KeyPath` or
/// `WritableKeyPath`, preserving cross-family hop ID equality.
///
/// - Note: macro-internal protocol — not intended for direct use by library clients.
public protocol DependentWritableHop<Root, Value> {
    associatedtype Root
    associatedtype Value
    static var value: WritableKeyPath<Root, Value> { get }
}

public extension DependentWritableHop {
    /// Per-property hop identity derived from Swift's interned `WritableKeyPath` object.
    ///
    /// Not a protocol requirement — every conformer shares this derivation.
    static var hopID: PathHopID {
        PathHopID(value)
    }
}
