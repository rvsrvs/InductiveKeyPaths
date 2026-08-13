import InductiveKeyPath
import KeyPathAlgebra
import TypeFamilies

/// Demonstrates extensional equality (`~=`) and the extensional partial order.
///
/// Same-morphism paths and identity-prefixed variants use `leaf(_:)`/`branch(_:tail:)`.
// MARK: - ExtensionalMatchExamples helpers

private func makeEmailPath() -> InductiveKeyPath.Branch<
    Blog, Author,
    InductiveKeyPath.Branch<
        Author, AuthorProfile,
        InductiveKeyPath.Branch<AuthorProfile, ContactInfo, InductiveKeyPath.Leaf<ContactInfo, String>>
    >
> {
    InductiveKeyPath.branch(
        Blog.OwnerHop.self,
        tail: InductiveKeyPath.branch(
            Author.ProfileHop.self,
            tail: InductiveKeyPath.branch(
                AuthorProfile.ContactHop.self,
                tail: InductiveKeyPath.leaf(ContactInfo.EmailHop.self)
            )
        )
    )
}

private func makeEmailPath3() -> some InductiveKeyPathElement<Blog, String> {
    InductiveKeyPath.branch(
        Blog.IdentityHop.self,
        tail: InductiveKeyPath.branch(
            Blog.OwnerHop.self,
            tail: InductiveKeyPath.branch(
                Author.ProfileHop.self,
                tail: InductiveKeyPath.branch(
                    AuthorProfile.ContactHop.self,
                    tail: InductiveKeyPath.leaf(ContactInfo.EmailHop.self)
                )
            )
        )
    )
}

private func makeEmailPath4() -> some InductiveKeyPathElement<Blog, String> {
    InductiveKeyPath.branch(
        Blog.IdentityHop.self,
        tail: InductiveKeyPath.branch(
            Blog.OwnerHop.self,
            tail: InductiveKeyPath.branch(
                Author.ProfileHop.self,
                tail: InductiveKeyPath.branch(
                    AuthorProfile.IdentityHop.self,
                    tail: InductiveKeyPath.branch(
                        AuthorProfile.ContactHop.self,
                        tail: InductiveKeyPath.leaf(ContactInfo.EmailHop.self)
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

    let ownerPath = InductiveKeyPath.leaf(Blog.OwnerHop.self)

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
