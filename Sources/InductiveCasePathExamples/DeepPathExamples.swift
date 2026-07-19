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
    // The expansion emits InductiveCasePath.Branch/Leaf GADT structs directly.
    let dataPath = #inductive(\HttpOutcome.Cases.success.data)
    print("2-hop path: HttpOutcome → SuccessResult → String")
    print("  Type: InductiveCasePath.Branch<HttpOutcome, SuccessResult, InductiveCasePath.Leaf<SuccessResult, String>>")
    print("  componentKeyPaths: \(dataPath.componentKeyPaths)")
    print()

    // A second binding to the same path — same GADT expansion, identical components.
    let dataPath2 = #inductive(\HttpOutcome.Cases.success.data)
    print("Same path — two independently constructed InductiveCasePath values:")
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

    // MARK: The redirect variant — same technique, different leaf

    let redirectPath = #inductive(\HttpOutcome.Cases.success.redirect)
    print("redirect path (same technique, different leaf):")
    print("  componentKeyPaths: \(redirectPath.componentKeyPaths)")
    print("  redirectPath.preview(outcome2): \(String(describing: redirectPath.preview(outcome2)))")
    print("  redirectPath.preview(outcome1): \(String(describing: redirectPath.preview(outcome1)))  ← nil")
    print()

    // MARK: Contrast: 1-hop path stops at SuccessResult

    let successPath = HttpOutcome.SuccessPath.value
    print("1-hop path HttpOutcome.SuccessPath.value (for comparison):")
    print("  Type:              InductiveCasePath.Leaf<HttpOutcome, SuccessResult>")
    print("  componentKeyPaths: \(successPath.componentKeyPaths)")
    print("  To reach String you need the 2-hop path \(dataPath.componentKeyPaths).")
    print()
}
