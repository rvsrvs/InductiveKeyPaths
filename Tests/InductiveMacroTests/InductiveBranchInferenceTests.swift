import InductiveKeyPath
import KeyPathAlgebra
import Testing

/// File-local domain — do not depend on ExampleModels layout.
private struct Blog {
    var owner: Author
}

private struct Author {
    var displayName: String
    var profile: AuthorProfile
}

private struct AuthorProfile {
    var bio: String
}

/// Phase 1 judge: unannotated `#inductiveBranch` must infer `Next` / `Tail` from the IIFE.
///
/// Kill-row classification (D6): **inference** — not hop-token. Annotated
/// `#inductiveBranch` type-checks (expander IIFE is fine). Unannotated `let`
/// fails with `generic parameter 'Tail' could not be inferred` (generic
/// skeleton / annotation required). Plan stops; do not start Phase 2.
struct InductiveBranchInferenceTests {
    @Test
    func unannotatedLet_infersBranchBlogAuthorLeaf() {
        let p = #inductiveBranch(\Blog.owner.displayName)
        let typed: InductiveKeyPath.Branch<
            Blog, Author, InductiveKeyPath.Leaf<Author, String>
        > = p
        _ = typed
    }

    @Test
    func readAuthorField_acceptsUnannotatedBranch() {
        let blog = Self.sampleBlog()
        let name = Self.readAuthorField(#inductiveBranch(\Blog.owner.displayName), from: blog)
        #expect(name == "Aria")
    }

    @Test
    func threeHop_infersNestedBranch() {
        let p = #inductiveBranch(\Blog.owner.profile.bio)
        let typed: InductiveKeyPath.Branch<
            Blog,
            Author,
            InductiveKeyPath.Branch<
                Author, AuthorProfile, InductiveKeyPath.Leaf<AuthorProfile, String>
            >
        > = p
        _ = typed
    }

    @Test
    func unannotatedLets_supportExtensionalMatch() {
        let p = #inductiveBranch(\Blog.owner.displayName)
        let q = #inductiveBranch(\Blog.owner.displayName)
        #expect(p ~= q)
    }

    private static func sampleBlog() -> Blog {
        Blog(owner: Author(displayName: "Aria", profile: AuthorProfile(bio: "bio")))
    }

    private static func readAuthorField<V>(
        _ path: InductiveKeyPath.Branch<Blog, Author, some InductiveKeyPathElement<Author, V>>,
        from blog: Blog
    ) -> V {
        blog[keyPath: path.keyPath]
    }
}
