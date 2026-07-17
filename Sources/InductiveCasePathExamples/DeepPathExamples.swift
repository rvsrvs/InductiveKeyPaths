import CasePathAlgebra

/// Demonstrates multi-hop InductiveCasePath composition: building a 2-hop path
/// from HttpOutcome through SuccessResult to a String payload.
///
/// A 2-hop case path is partial at *both* hops: preview returns nil when either
/// the outer case (HttpOutcome) or the inner case (SuccessResult) does not match.
/// This mirrors how InductiveKeyPath composes struct-property hops, but each hop
/// is now a partial rather than a total function.
public func runDeepPathExamples() {
    print("=== Deep Path Composition Examples ===")
    print()

    // MARK: Building the 2-hop path

    // #inductive constructs an InductiveCasePath from a key path literal.
    // The explicit type annotation selects the Next-preserving overload over
    // the AnyInductiveCasePath overload.
    let dataPath: InductiveCasePath<HttpOutcome, SuccessResult, String> =
        #inductive(\HttpOutcome.Cases.success.data)
    print("2-hop path: HttpOutcome → SuccessResult → String")
    print("  Type: InductiveCasePath<HttpOutcome, SuccessResult, String>")
    print("  componentKeyPaths: \(dataPath.componentKeyPaths)")
    print()

    // The type annotation drives overload selection: annotating with
    // InductiveCasePath<HttpOutcome, SuccessResult, String> selects the Next-preserving overload.
    let dataPath2: InductiveCasePath<HttpOutcome, SuccessResult, String> =
        #inductive(\HttpOutcome.Cases.success.data)
    print("Same path — type annotation selects the Next-preserving overload:")
    print("  dataPath2.componentKeyPaths: \(dataPath2.componentKeyPaths)  ← identical")
    print()

    // MARK: preview() on the 2-hop path

    let outcome1 = HttpOutcome.success(.data("{ \"status\": \"ok\" }"))
    let outcome2 = HttpOutcome.success(.redirect("https://new.example.com"))
    let outcome3 = HttpOutcome.clientError(404)

    print("preview() on the 2-hop path:")
    print("  outcome1 = .success(.data(...))")
    print("  dataPath.preview(outcome1): \(String(describing: dataPath.preview(outcome1)))")
    print()
    print("  outcome2 = .success(.redirect(...))  — outer case matches, inner does not")
    print("  dataPath.preview(outcome2): \(String(describing: dataPath.preview(outcome2)))  ← nil")
    print()
    print("  outcome3 = .clientError(404)  — outer case does not match")
    print("  dataPath.preview(outcome3): \(String(describing: dataPath.preview(outcome3)))  ← nil")
    print()

    // MARK: review() on the 2-hop path — always constructs the full nested structure

    let reviewed = dataPath.review("{ \"synthesised\": true }")
    _ = reviewed
    print("review() builds the full nested case structure:")
    print("  dataPath.review(\"...\") → .success(.data(\"...\"))")
    print("  Outer case: .success (hop 1 in reverse)")
    print("  Inner case: .data   (hop 2 in reverse)")
    print()

    // MARK: AnyInductiveCasePath — same literal, Next erased

    // Without a type annotation the same literal selects the AnyInductiveCasePath overload,
    // erasing SuccessResult (the intermediate type) from the static signature.
    let anyDataPath = #inductive(\HttpOutcome.Cases.success.data)
    print("AnyInductiveCasePath — no annotation erases Next (SuccessResult):")
    print("  Type: AnyInductiveCasePath<HttpOutcome, String>")
    print("  componentKeyPaths: \(anyDataPath.componentKeyPaths)  ← identical to the typed form")
    print("  anyDataPath.preview(outcome1): \(String(describing: anyDataPath.preview(outcome1)))")
    print("  anyDataPath.preview(outcome3): \(String(describing: anyDataPath.preview(outcome3)))  ← nil")
    print()

    // The redirect variant: 2-hop path to a different SuccessResult case.
    // Same pattern — no annotation → AnyInductiveCasePath, Next erased.
    let anyRedirectPath = #inductive(\HttpOutcome.Cases.success.redirect)
    print("AnyInductiveCasePath for redirect (same technique, different leaf):")
    print("  componentKeyPaths: \(anyRedirectPath.componentKeyPaths)")
    print("  anyRedirectPath.preview(outcome2): \(String(describing: anyRedirectPath.preview(outcome2)))")
    print("  anyRedirectPath.preview(outcome1): \(String(describing: anyRedirectPath.preview(outcome1)))  ← nil")
    print()

    // MARK: Contrast: 1-hop path stops at SuccessResult

    let successPath = HttpOutcome.Prisms.success
    print("1-hop path HttpOutcome.Prisms.success (for comparison):")
    print("  Type:              InductiveCasePath<HttpOutcome, Never, SuccessResult>")
    print("  componentKeyPaths: \(successPath.componentKeyPaths)")
    print("  To reach String you need the 2-hop path \(dataPath.componentKeyPaths).")
    print()
}
