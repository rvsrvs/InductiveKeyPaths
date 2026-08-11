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
/// letting subsequent hops reference `_H{n}.Value.XxxHop` without the macro naming
/// the intermediate type at expansion time.
///
/// - Note: macro-internal protocol — not intended for direct use by library clients.
public protocol DependentHop<Root, Value> {
    associatedtype Root
    associatedtype Value
    static var value: KeyPath<Root, Value> { get }
}

/// `WritableKeyPath` variant used by `#inductiveWritable` macro expansions.
///
/// - Note: macro-internal protocol — not intended for direct use by library clients.
public protocol DependentWritableHop<Root, Value> {
    associatedtype Root
    associatedtype Value
    static var value: WritableKeyPath<Root, Value> { get }
}
