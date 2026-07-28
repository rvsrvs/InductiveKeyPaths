import InductiveKeyPath
import TypeFamilies

// MARK: - NonCopyableInductiveKeyPath — read-only sibling fixture (Plan 3.7 Phase 1)

//
// Proves the non-copyable read-only lens sibling end-to-end: a `~Copyable` `Branch`/`Leaf` chain is
// built and then read — never copied wholesale — through a `borrowing get`, and its cut-eliminated
// `componentKeyPaths` normal form is inspected through the shared `NonCopyableInductivePath` bound.
// The shipping `Copyable` `InductiveKeyPath` family is untouched (Plan 3.7 D1); this is the additive
// sibling reached by naming `NonCopyableInductiveKeyPath.Leaf`/`.Branch` directly (Plan 3.7 D5).
//

/// A small product domain: an `Address` nested in a `Person`, focused two hops deep.
private struct NonCopyableAddress {
    let city: String
}

private struct NonCopyablePerson {
    let address: NonCopyableAddress
}

/// Reads the cut-eliminated `componentKeyPaths` off any non-copyable optic through the shared
/// borrowing bound — a `borrowing` receiver, so the chain is never copied.
private func componentNames(
    of path: borrowing some NonCopyableInductivePath & ~Copyable & ~Escapable
) -> [String] {
    path.componentKeyPaths
}

/// Builds a two-hop `~Copyable` key-path chain, reads the focused `Value` without copying the chain,
/// and inspects its borrowing normal form.
public func runNonCopyableGADTExample() {
    let chain = NonCopyableInductiveKeyPath.Branch(
        step: \NonCopyablePerson.address,
        name: "address",
        tail: NonCopyableInductiveKeyPath.Leaf(step: \NonCopyableAddress.city, name: "city")
    )
    let person = NonCopyablePerson(address: NonCopyableAddress(city: "Kyoto"))

    // Zero-copy read: `get` borrows the chain rather than copying it.
    let city = chain.get(person)
    print("NonCopyableInductiveKeyPath focused value: \(city)")

    // Borrowing path inspection through the shared `NonCopyableInductivePath` bound.
    print("NonCopyableInductiveKeyPath componentKeyPaths: \(componentNames(of: chain))")
}

// MARK: - NonCopyableInductiveCasePath — prism sibling fixture (Plan 3.7 Phase 2)

//
// Proves the non-copyable prism sibling end-to-end and checks the two prism round-trip laws on a
// `~Copyable` `Leaf` — never copied wholesale: `preview`/`review` are `borrowing` reads. The shipping
// `Copyable` `InductiveCasePath` family is untouched (Plan 3.7 D1); this is the additive sibling reached
// by naming `NonCopyableInductiveCasePath.Leaf`/`.Branch` directly (Plan 3.7 D5).
//

/// A small sum domain focused through an enum case.
private enum NonCopyableColor: CasePathable, Equatable {
    case rgb(Int)
    case named(String)

    struct AllCasePaths {
        var rgb: AnyCasePath<NonCopyableColor, Int> {
            AnyCasePath(
                embed: NonCopyableColor.rgb,
                extract: {
                    if case let .rgb(v) = $0 {
                        v
                    } else {
                        nil
                    }
                }
            )
        }

        var named: AnyCasePath<NonCopyableColor, String> {
            AnyCasePath(
                embed: NonCopyableColor.named,
                extract: {
                    if case let .named(v) = $0 {
                        v
                    } else {
                        nil
                    }
                }
            )
        }
    }

    static var allCasePaths: AllCasePaths {
        AllCasePaths()
    }
}

/// Builds a `~Copyable` prism `Leaf`, checks both prism round-trip laws through the `borrowing`
/// `preview`/`review` pair (never copying the chain), and inspects its borrowing normal form.
public func runNonCopyableCasePathExample() {
    let prism = NonCopyableInductiveCasePath.Leaf(casePath: \NonCopyableColor.Cases.rgb, name: "rgb")

    // Prism law `review`∘`preview`: previewing an embedded value round-trips to that value.
    let embedded = prism.review(42)
    let previewLaw = prism.preview(embedded) == 42
    print("NonCopyableInductiveCasePath review-then-preview law holds: \(previewLaw)")

    // Prism law `preview`∘`review`: reviewing a previewed value rebuilds a matching root.
    let root = NonCopyableColor.rgb(7)
    let reviewLaw = prism.preview(root).map { prism.review($0) == root } ?? false
    print("NonCopyableInductiveCasePath preview-then-review law holds: \(reviewLaw)")

    // Kleisli(Maybe) partiality: a non-matching root previews to `nil`.
    let missIsNil = prism.preview(.named("teal")) == nil
    print("NonCopyableInductiveCasePath non-matching preview is nil: \(missIsNil)")

    // Borrowing path inspection through the shared `NonCopyableInductivePath` bound.
    print("NonCopyableInductiveCasePath componentKeyPaths: \(componentNames(of: prism))")
}

// MARK: - NonCopyableInductiveWritableKeyPath — writable-lens sibling fixture (Plan 3.7 Phase 3)

//
// Proves the non-copyable writable-lens sibling end-to-end and checks the three lens laws on a
// `~Copyable` `Branch` chain — never copied wholesale: `get`/`set`/`modify` are `borrowing` reads of the
// path that mutate through `inout Root`. The shipping `Copyable` `InductiveWritableKeyPath` family is
// untouched (Plan 3.7 D1); this is the additive sibling reached by naming
// `NonCopyableInductiveWritableKeyPath.Leaf`/`.Branch` directly (Plan 3.7 D5).
//

/// A small mutable product domain: a `MutableAddress` nested in a `MutablePerson`, focused two hops deep.
private struct NonCopyableMutableAddress {
    var city: String
}

private struct NonCopyableMutablePerson {
    var address: NonCopyableMutableAddress
}

/// Builds a two-hop `~Copyable` writable chain and checks the three lens laws through the `borrowing`
/// `get`/`set`/`modify` surface (never copying the chain), then inspects its borrowing normal form.
public func runNonCopyableWritableKeyPathExample() {
    let lens = NonCopyableInductiveWritableKeyPath.Branch(
        step: \NonCopyableMutablePerson.address,
        name: "address",
        tail: NonCopyableInductiveWritableKeyPath.Leaf(step: \NonCopyableMutableAddress.city, name: "city")
    )
    let person = NonCopyableMutablePerson(address: NonCopyableMutableAddress(city: "Kyoto"))

    // Lens law get-set: setting the value that `get` returns leaves the root unchanged.
    var getSet = person
    lens.set(&getSet, to: lens.get(getSet))
    print("NonCopyableInductiveWritableKeyPath get-set law holds: \(getSet.address.city == person.address.city)")

    // Lens law set-get: after setting a value, `get` returns exactly that value.
    var setGet = person
    lens.set(&setGet, to: "Osaka")
    print("NonCopyableInductiveWritableKeyPath set-get law holds: \(lens.get(setGet) == "Osaka")")

    // Lens law set-set: the second set wins.
    var setSet = person
    lens.set(&setSet, to: "Nara")
    lens.set(&setSet, to: "Kobe")
    print("NonCopyableInductiveWritableKeyPath set-set law holds: \(lens.get(setSet) == "Kobe")")

    // `modify` mutates the focused value in place.
    var modified = person
    lens.modify(&modified) { $0 += "!" }
    print("NonCopyableInductiveWritableKeyPath modify result: \(lens.get(modified))")

    // Borrowing path inspection through the shared `NonCopyableInductivePath` bound.
    print("NonCopyableInductiveWritableKeyPath componentKeyPaths: \(componentNames(of: lens))")
}

// MARK: - Borrowing path algebra — cross-variant comparison fixture (Plan 3.7 Phase 4/5)

//
// Proves the Phase 4 borrowing path algebra end-to-end: `~=` / prefix-comparison and the named
// `borrowing*` methods compare two `~Copyable` optics over their cut-eliminated `componentKeyPaths`
// normal form — never copying either chain. The comparison rides the shared
// `NonCopyableInductivePath` bound, so it is total across the read-only, prism, and writable
// variants and their cross-variant combinations (here a read-only `Branch` against a writable
// `Leaf` that prefixes it). Each borrowing comparison is bound into a `let` before printing, since
// string interpolation would otherwise capture the `borrowing` operand.
//

/// Builds a two-hop read-only chain and the one-hop writable prefix of its head, then demonstrates
/// borrowing subpath/superpath/equality comparison over the two `~Copyable` paths without copying
/// either chain.
public func runNonCopyableBorrowingAlgebraExample() {
    let full = NonCopyableInductiveKeyPath.Branch(
        step: \NonCopyableMutablePerson.address,
        name: "address",
        tail: NonCopyableInductiveKeyPath.Leaf(step: \NonCopyableMutableAddress.city, name: "city")
    )
    let prefix = NonCopyableInductiveWritableKeyPath.Leaf(
        step: \NonCopyableMutablePerson.address,
        name: "address"
    )

    // `prefix` (["address"]) is a superpath of `full` (["address", "city"]): its components prefix
    // `full`'s. Named-method and operator surfaces agree (the operators forward to the methods).
    let prefixIsSuperpath = prefix.isBorrowingSuperpath(of: full)
    let superpathOperator = prefix >=~ full
    print("NonCopyableInductivePath prefix is superpath of full: \(prefixIsSuperpath)")
    print("NonCopyableInductivePath >=~ agrees with isBorrowingSuperpath: \(superpathOperator == prefixIsSuperpath)")

    // Conversely, `full` is a subpath of `prefix`.
    let fullIsSubpath = full.isBorrowingSubpath(of: prefix)
    print("NonCopyableInductivePath full is subpath of prefix: \(fullIsSubpath)")

    // Distinct paths do not match extensionally.
    let matches = prefix.borrowingMatches(full)
    print("NonCopyableInductivePath distinct paths match: \(matches)")
}
