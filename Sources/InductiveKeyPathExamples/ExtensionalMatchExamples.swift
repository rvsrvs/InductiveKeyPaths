import InductiveKeyPath
import KeyPathAlgebra
import TypeFamilies

/// Demonstrates extensional equality (~=) and the extensional partial order (>=~, <=~, >~, <~).
///
/// Extensional equality (`~=`) tests whether two paths represent the same morphism by
/// comparing their cut-eliminated component sequences, regardless of how they were
/// constructed. Identity hops (`\.self`) insert a `SelfHop` into components; two paths
/// with different `SelfHop` insertions may not be extensionally equal in Phase 3
/// (cut-elimination is a Phase 5+ concern). The extensional partial order (>=~ etc.)
/// uses `HopSequence.isPrefixOf`.
///
/// Phase 3: `componentKeyPaths` ([String]) removed. Structural comparisons now use
/// `components.isPrefixOf` directly. `#inductive` macro replaced by direct GADT
/// construction using hop tokens from Models+HopTokens.swift.
// MARK: - ExtensionalMatchExamples helpers

private typealias EmailBranch = InductiveKeyPath.Branch<
    Blog, Author,
    InductiveKeyPath.Branch<
        Author, AuthorProfile,
        InductiveKeyPath.Branch<AuthorProfile, ContactInfo, InductiveKeyPath.Leaf<ContactInfo, String>>
    >
>

private func makeEmailPath() -> EmailBranch {
    InductiveKeyPath.Branch(
        step: \Blog.owner, hopID: PathHopID(Blog.OwnerHop.self),
        tail: InductiveKeyPath.Branch(
            step: \.profile, hopID: PathHopID(Author.ProfileHop.self),
            tail: InductiveKeyPath.Branch(
                step: \.contact, hopID: PathHopID(AuthorProfile.ContactHop.self),
                tail: InductiveKeyPath.Leaf(
                    step: \.email, hopID: PathHopID(ContactInfo.EmailHop.self)
                )
            )
        )
    )
}

private func makeEmailPath3() -> InductiveKeyPath.Branch<
    Blog, Blog,
    InductiveKeyPath.Branch<
        Blog, Author,
        InductiveKeyPath.Branch<
            Author, AuthorProfile,
            InductiveKeyPath.Branch<
                AuthorProfile, ContactInfo,
                InductiveKeyPath.Leaf<ContactInfo, String>
            >
        >
    >
> {
    InductiveKeyPath.Branch(
        step: \Blog.self, hopID: PathHopID(SelfHop.self),
        tail: InductiveKeyPath.Branch(
            step: \Blog.owner, hopID: PathHopID(Blog.OwnerHop.self),
            tail: InductiveKeyPath.Branch(
                step: \.profile, hopID: PathHopID(Author.ProfileHop.self),
                tail: InductiveKeyPath.Branch(
                    step: \.contact, hopID: PathHopID(AuthorProfile.ContactHop.self),
                    tail: InductiveKeyPath.Leaf(
                        step: \.email, hopID: PathHopID(ContactInfo.EmailHop.self)
                    )
                )
            )
        )
    )
}

private func makeEmailPath4() -> InductiveKeyPath.Branch<
    Blog, Blog,
    InductiveKeyPath.Branch<
        Blog, Author,
        InductiveKeyPath.Branch<
            Author, AuthorProfile,
            InductiveKeyPath.Branch<
                AuthorProfile, AuthorProfile,
                InductiveKeyPath.Branch<
                    AuthorProfile, ContactInfo,
                    InductiveKeyPath.Leaf<ContactInfo, String>
                >
            >
        >
    >
> {
    InductiveKeyPath.Branch(
        step: \Blog.self, hopID: PathHopID(SelfHop.self),
        tail: InductiveKeyPath.Branch(
            step: \Blog.owner, hopID: PathHopID(Blog.OwnerHop.self),
            tail: InductiveKeyPath.Branch(
                step: \.profile, hopID: PathHopID(Author.ProfileHop.self),
                tail: InductiveKeyPath.Branch(
                    step: \.self, hopID: PathHopID(SelfHop.self),
                    tail: InductiveKeyPath.Branch(
                        step: \AuthorProfile.contact,
                        hopID: PathHopID(AuthorProfile.ContactHop.self),
                        tail: InductiveKeyPath.Leaf(
                            step: \.email, hopID: PathHopID(ContactInfo.EmailHop.self)
                        )
                    )
                )
            )
        )
    )
}

public func runExtensionalMatchExamples() {
    print("=== Extensional Equality (~=) and Partial Order (>=~, <=~, >~, <~) ===")
    print()

    let emailPath = makeEmailPath()
    let emailPath2 = makeEmailPath()
    let emailPath3 = makeEmailPath3()
    let emailPath4 = makeEmailPath4()

    print("Paths constructed from the same Blog chain:")
    print("  emailPath  ~= emailPath2 (identical): \(emailPath ~= emailPath2)")
    print()

    print("Extensional equality (~=) — same morphism:")
    print("  emailPath  ~= emailPath2: \(emailPath ~= emailPath2)")
    print("  emailPath3 ~= emailPath4: \(emailPath3 ~= emailPath4)")
    print()

    print("Hash alignment with ~= — identical paths hash identically:")
    print("  emailPath.hashValue  == emailPath2.hashValue: \(emailPath.hashValue == emailPath2.hashValue)")
    print()

    let ownerPath = InductiveKeyPath.Leaf(
        step: \Blog.owner, hopID: PathHopID(Blog.OwnerHop.self)
    )

    print("Extensional partial order — prefix relation:")
    print()

    print("ownerPath >=~ emailPath (owner is a prefix of email):")
    print("  ownerPath  >=~ emailPath:  \(ownerPath >=~ emailPath)")
    print("  emailPath  <=~ ownerPath:  \(emailPath <=~ ownerPath)")
    print()

    print("Strict extensional order (>~ and <~):")
    print("  ownerPath >~ emailPath:  \(ownerPath >~ emailPath)")
    print("  emailPath <~ ownerPath:  \(emailPath <~ ownerPath)")
    print()
}
