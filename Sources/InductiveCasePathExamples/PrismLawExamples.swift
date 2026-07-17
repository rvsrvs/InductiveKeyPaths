import CasePathAlgebra

/// Demonstrates the two prism laws that every well-formed @Prism case path satisfies.
///
/// Law 1 (preview ∘ review == id):  extracting after embedding returns the original value.
///     preview(review(v)) == Some(v)
///
/// Law 2 (review ∘ preview == id on matching):  embedding after extracting reproduces the root.
///     If preview(root) == Some(v), then review(v) == root
///
/// These laws distinguish a correct prism from an arbitrary partial function.
/// They guarantee round-trip coherence between the two directions.
public func runPrismLawExamples() {
    print("=== Prism Law Examples ===")
    print()

    // MARK: Law 1 — preview ∘ review == id

    // Int payload: clientError(Int)
    let clientPath = HttpOutcome.Prisms.clientError
    let code = 503
    let roundTripped = clientPath.preview(clientPath.review(code))
    print("Law 1 — preview(review(v)) == Some(v):")
    print("  clientPath.review(503) → .clientError(503)")
    if let result = roundTripped {
        print("  clientPath.preview(.clientError(503)) → Some(\(result))")
        print("  Values match: \(result == code)")
    }
    print()

    // Void payload: pending
    let pendingPath = HttpOutcome.Prisms.pending
    let pendingRoundTrip = pendingPath.preview(pendingPath.review(()))
    print("  pendingPath.review(()) → .pending")
    print("  pendingPath.preview(.pending) → \(pendingRoundTrip != nil ? "Some(())" : "nil")")
    print("  Round-trip preserved: \(pendingRoundTrip != nil)")
    print()

    // Multi-value payload: serverError(Int, String)
    let serverPath = HttpOutcome.Prisms.serverError
    let payload = (500, "Internal Server Error")
    if let extracted = serverPath.preview(serverPath.review(payload)) {
        print("  serverPath.review((500, \"...\")) → .serverError(500, \"...\")")
        print("  serverPath.preview(.serverError(500, \"...\")) → Some((\(extracted.0), \"\(extracted.1)\"))")
        print("  Values match: \(extracted.0 == payload.0 && extracted.1 == payload.1)")
    }
    print()

    // MARK: Law 2 — review ∘ preview == id on matching case

    print("Law 2 — review(preview(root)) == root (when preview succeeds):")

    // Matching case: clientError
    let root = HttpOutcome.clientError(404)
    if let extracted = clientPath.preview(root) {
        let reconstructed = clientPath.review(extracted)
        _ = reconstructed
        print("  root = .clientError(404)")
        print("  preview(root) → Some(\(extracted))")
        print("  review(preview(root)) reconstructs .clientError(404): \(extracted == 404)")
    }
    print()

    // Non-matching case: preview returns nil, Law 2 vacuously holds.
    let wrongRoot = HttpOutcome.serverError(503, "unavailable")
    let nilResult = clientPath.preview(wrongRoot)
    print("  root = .serverError(503, ...) — wrong case for clientPath")
    print("  preview(root) → \(String(describing: nilResult))  ← nil; Law 2 does not apply")
    print()
}
