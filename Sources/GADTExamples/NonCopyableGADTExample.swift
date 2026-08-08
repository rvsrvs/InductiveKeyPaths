import InductiveKeyPath
import TypeFamilies

// MARK: - NonCopyableInductiveKeyPath — read-only sibling fixture (Plan 3.7 Phase 1)

//
// Phase 3: `name: StaticString` replaced by `hopID: PathHopID`. `componentKeyPaths` normal form and
// the borrowing algebra (`borrowingMatches`, `isBorrowingSuperpath`, `isBorrowingSubpath`, `>=~`,
// `<=~`, `>~`, `<~`) are removed from `NonCopyableInductivePath` — they depended on `[String]`
// normal form which required `name: StaticString`. Phase 4 will re-add the borrowing algebra
// via `HopSequence.isPrefixOf` once the non-copyable protocols gain `Components: HopSequence`.
//
// This example now demonstrates construction, zero-copy read, and `keyPath`-based navigation only.
//

/// A small product domain: an `Address` nested in a `Person`, focused two hops deep.
private struct NonCopyableAddress {
    let city: String
}

private struct NonCopyablePerson {
    let address: NonCopyableAddress
}

/// Zero-byte hop token enums for the private product domain.
private enum PersonAddressHop {}
private enum AddressCityHop {}

/// Builds a two-hop `~Copyable` key-path chain, reads the focused `Value` without copying the chain.
public func runNonCopyableGADTExample() {
    let chain = NonCopyableInductiveKeyPath.Branch(
        step: \NonCopyablePerson.address,
        hopID: PathHopID(PersonAddressHop.self),
        tail: NonCopyableInductiveKeyPath.Leaf(
            step: \NonCopyableAddress.city,
            hopID: PathHopID(AddressCityHop.self)
        )
    )
    let person = NonCopyablePerson(address: NonCopyableAddress(city: "Kyoto"))

    // Zero-copy read: `get` borrows the chain rather than copying it.
    let city = chain.get(person)
    print("NonCopyableInductiveKeyPath focused value: \(city)")
    print("NonCopyableInductiveKeyPath keyPath: \(chain.keyPath)")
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
        var rgb: CasePathAccessor<NonCopyableColor, Int> {
            CasePathAccessor(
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

        var named: CasePathAccessor<NonCopyableColor, String> {
            CasePathAccessor(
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

/// Zero-byte hop token enum for NonCopyableColor.
private enum ColorRGBHop {}

/// Builds a `~Copyable` prism `Leaf`, checks both prism round-trip laws through the `borrowing`
/// `preview`/`review` pair (never copying the chain).
public func runNonCopyableCasePathExample() {
    let prism = NonCopyableInductiveCasePath.Leaf(
        casePath: \NonCopyableColor.Cases.rgb,
        hopID: PathHopID(ColorRGBHop.self)
    )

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

/// Zero-byte hop token enums for the private mutable product domain.
private enum MutablePersonAddressHop {}
private enum MutableAddressCityHop {}

/// Builds a two-hop `~Copyable` writable chain and checks the three lens laws through the `borrowing`
/// `get`/`set`/`modify` surface (never copying the chain).
public func runNonCopyableWritableKeyPathExample() {
    let lens = NonCopyableInductiveWritableKeyPath.Branch(
        step: \NonCopyableMutablePerson.address,
        hopID: PathHopID(MutablePersonAddressHop.self),
        tail: NonCopyableInductiveWritableKeyPath.Leaf(
            step: \NonCopyableMutableAddress.city,
            hopID: PathHopID(MutableAddressCityHop.self)
        )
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
}

// MARK: - Borrowing path algebra — Phase 4 placeholder

//
// Phase 4 will restore the borrowing path algebra (`borrowingMatches`, `isBorrowingSuperpath`,
// `isBorrowingSubpath`, `>=~`, `<=~`, `>~`, `<~`) using `HopSequence.isPrefixOf` once the
// non-copyable operation protocols gain `Components: HopSequence`. See Phase 4 plan for details.
//

/// Placeholder: demonstrates that `keyPath` composition is available on non-copyable chains.
public func runNonCopyableBorrowingAlgebraExample() {
    let full = NonCopyableInductiveKeyPath.Branch(
        step: \NonCopyableMutablePerson.address,
        hopID: PathHopID(MutablePersonAddressHop.self),
        tail: NonCopyableInductiveKeyPath.Leaf(
            step: \NonCopyableMutableAddress.city,
            hopID: PathHopID(MutableAddressCityHop.self)
        )
    )
    let city = full.get(NonCopyableMutablePerson(address: NonCopyableMutableAddress(city: "Tokyo")))
    print("NonCopyableBorrowingAlgebra placeholder — composed keyPath focuses: \(city)")
    print("(Phase 4 will add borrowing >=~, <=~, >~, <~ operators.)")
}
