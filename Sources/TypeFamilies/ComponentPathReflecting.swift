// MARK: - ComponentPathReflecting

/// The shared observable surface the `componentKeyPaths` path algebra rides on — the cut-eliminated
/// property-name sequence that names an optic path in root-to-value order.
///
/// Both product key-path families expose this: `KeyPathOperations` (read-only ``InductiveKeyPath``)
/// and `WritableKeyPathOperations` (read-write ``InductiveWritableKeyPath``) refine it. The
/// `~=`/ordering/`KeyPathRelationship` algebra is defined over this single bound (Plan 3 D4), so one
/// set of operator spellings covers both families and cross-family comparison — no per-family
/// duplication and no new spellings.
public protocol ComponentPathReflecting<Root, Value> {
    associatedtype Root
    associatedtype Value

    #if !EMBEDDED_SWIFT
        /// Property names in root-to-value order; identity hops (`\.self`) are cut-eliminated.
        ///
        /// Gated `#if !EMBEDDED_SWIFT` (Plan
        /// `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk`, D3): the `[String]`
        /// normal form allocates heap, so the embedded path rides the structural `StaticString` peel
        /// algebra (`_firstComponent`/`_dropFirstThen`/`_checkPrefix`) instead.
        var componentKeyPaths: [String] {
            get
        }
    #endif
}
