import CasePathAlgebra

/// Demonstrates the superpath / subpath partial order on InductiveCasePath.
///
/// Case paths from the same root form a forest under the prefix relation:
/// shorter paths (fewer components) are superpaths of longer paths that share their prefix.
/// A 1-hop path is a superpath of any 2-hop path that extends it.
///
/// Practical application: when a deeply-nested enum value changes, every observer
/// registered on an ancestor path must also be re-evaluated. isSuperpath identifies
/// exactly those ancestors — the same role it plays on the lens (struct) side.
public func runPartialOrderExamples() {
    print("=== Partial Order: isSuperpath / isSubpath ===")
    print()

    // A family of paths rooted at HttpOutcome:
    //
    //   successPath   = ["success"]             (1 hop — superpath of dataPath, redirectPath)
    //   dataPath      = ["success", "data"]     (2 hops — subpath of successPath)
    //   redirectPath  = ["success", "redirect"] (2 hops — sibling of dataPath)
    //   clientPath    = ["clientError"]         (1 hop — unrelated to the success branch)
    //
    let successPath = HttpOutcome.Prisms.success // InductiveCasePath<HttpOutcome, Never, SuccessResult>
    let clientPath = HttpOutcome.Prisms.clientError // InductiveCasePath<HttpOutcome, Never, Int>

    let dataPath = InductiveCasePath(
        \HttpOutcome.Cases.success, name: "success",
        SuccessResult.Prisms.data // InductiveCasePath<SuccessResult, Never, String>
    )
    let redirectPath = InductiveCasePath(
        \HttpOutcome.Cases.success, name: "success",
        SuccessResult.Prisms.redirect
    )

    // MARK: isSuperpath — the prefix relation

    print("isSuperpath (ancestor is a prefix of descendant):")
    print("  successPath >= dataPath:     \(successPath.isSuperpath(of: dataPath))") // true
    print("  successPath >= redirectPath: \(successPath.isSuperpath(of: redirectPath))") // true
    print("  successPath >= clientPath:   \(successPath.isSuperpath(of: clientPath))") // false: different branch
    print("  dataPath    >= redirectPath: \(dataPath.isSuperpath(of: redirectPath))") // false: siblings
    print()

    // MARK: isSubpath — the inverse relation

    print("isSubpath (descendant has ancestor as its prefix):")
    print("  dataPath     <= successPath:  \(dataPath.isSubpath(of: successPath))") // true
    print("  redirectPath <= successPath:  \(redirectPath.isSubpath(of: successPath))") // true
    print("  clientPath   <= successPath:  \(clientPath.isSubpath(of: successPath))") // false
    print("  dataPath     <= redirectPath: \(dataPath.isSubpath(of: redirectPath))") // false: siblings
    print()

    // MARK: Reflexivity — every path is its own superpath and subpath

    print("Reflexivity:")
    print("  successPath >= successPath: \(successPath.isSuperpath(of: successPath))")
    print("  dataPath    >= dataPath:    \(dataPath.isSuperpath(of: dataPath))")
    print()

    // MARK: componentKeyPaths confirm the prefix relationship

    print("componentKeyPaths:")
    print("  successPath:  \(successPath.componentKeyPaths)")
    print("  dataPath:     \(dataPath.componentKeyPaths)")
    print("  redirectPath: \(redirectPath.componentKeyPaths)")
    print("  clientPath:   \(clientPath.componentKeyPaths)")
    print()

    // MARK: Practical use — change propagation

    // When dataPath changes, every observer registered on an ancestor path must be notified.
    // An ancestor is any path that is a superpath of (i.e. a prefix of) the changed path.
    let changed = dataPath

    print("Registered paths that must be re-evaluated when 'dataPath' changes:")
    for (label, isSup) in [
        ("successPath", successPath.isSuperpath(of: changed)),
        ("dataPath", dataPath.isSuperpath(of: changed)), // reflexive — the changed path itself
        ("redirectPath", redirectPath.isSuperpath(of: changed)), // sibling — not a superpath
        ("clientPath", clientPath.isSuperpath(of: changed)), // different branch
    ] {
        let mark = isSup ? "✓" : "✗"
        print("  \(mark) \(label)")
    }
    print()
}
