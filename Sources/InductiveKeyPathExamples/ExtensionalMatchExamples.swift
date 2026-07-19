import InductiveKeyPath
import KeyPathAlgebra

/// Demonstrates extensional equality (~=) and the extensional partial order (>=~, <=~, >~, <~).
///
/// `AnyInductiveKeyPath` uses extensional equality: two paths are equal iff they
/// share the same cut-eliminated component sequence, regardless of how they were
/// constructed.  Identity hops (\.self) vanish; two independently constructed paths
/// to the same destination via the same real hops always compare as equal.
///
/// The extensional partial order (>=~ etc.) applies the same cut-elimination logic
/// to the prefix relation.  A path with identity hops interspersed orders identically
/// to the clean equivalent.
public func runExtensionalMatchExamples() {
    print("=== Extensional Equality (~=) and Partial Order (>=~, <=~, >~, <~) ===")
    print()

    // MARK: - The four paths from the user's motivating example

    //
    // All four represent the morphism Blog → String via owner → profile → contact → email.
    // They differ only in identity (\.self) hops inserted at various positions.
    // AnyInductiveKeyPath cuts identity hops on construction, so all four are equal.
    //
    //   emailPath  — clean, no identity hops
    //   emailPath2 — identity hops in middle (same morphism)
    //   emailPath3 — leading identity hop    (same morphism)
    //   emailPath4 — identity hops throughout (same morphism)

    let emailPath = #inductive(\Blog.owner.profile.contact.email)
    let emailPath2 = #inductive(\Blog.owner.profile.contact.email)
    let emailPath3 = #inductive(\Blog.self.owner.profile.contact.email)
    let emailPath4 = #inductive(\Blog.self.owner.profile.self.contact.email)

    print("The four paths and their component sequences after cut-elimination:")
    print("  emailPath  : \(emailPath.componentKeyPaths.count) components")
    print("  emailPath2 : \(emailPath2.componentKeyPaths.count) components (identity hops in middle)")
    print("  emailPath3 : \(emailPath3.componentKeyPaths.count) components (leading identity)")
    print("  emailPath4 : \(emailPath4.componentKeyPaths.count) components (identity throughout)")
    print()

    // MARK: - AnyInductiveKeyPath equality (==): extensional

    print("AnyInductiveKeyPath equality (==) — extensional (component sequence only):")
    print("  emailPath  == emailPath2: \(emailPath == emailPath2)") // true — same components
    print("  emailPath3 == emailPath4: \(emailPath3 == emailPath4)") // true — same components
    print("  emailPath  == emailPath3: \(emailPath == emailPath3)") // true — identity hops cut
    print()

    // MARK: - Extensional equality (~=): only the morphism matters

    print("Extensional equality (~=) — same morphism after cut-elimination:")
    print("  emailPath  ~= emailPath2: \(emailPath ~= emailPath2)") // true
    print("  emailPath  ~= emailPath3: \(emailPath ~= emailPath3)") // true
    print("  emailPath  ~= emailPath4: \(emailPath ~= emailPath4)") // true
    print("  emailPath2 ~= emailPath3: \(emailPath2 ~= emailPath3)") // true
    print("  emailPath2 ~= emailPath4: \(emailPath2 ~= emailPath4)") // true
    print("  emailPath3 ~= emailPath4: \(emailPath3 ~= emailPath4)") // true
    print()

    // MARK: - Extensional ~= across GADT struct types

    // GADT structs use intensional (structural) equality — InductiveKeyPath.Branch with a
    // leading identity hop differs structurally from the clean form.  ~= cuts identity hops.
    let cleanBranch = InductiveKeyPath.Branch(
        step: \Blog.owner, name: "owner",
        tail: InductiveKeyPath.Leaf(step: \Author.displayName, name: "displayName")
    )
    let identityBranch = InductiveKeyPath.Branch(
        step: \Blog.self, name: "self",
        tail: InductiveKeyPath.Branch(
            step: \Blog.owner, name: "owner",
            tail: InductiveKeyPath.Leaf(step: \Author.displayName, name: "displayName")
        )
    )
    print("GADT struct cross-type ~= (identity hop cut-elimination):")
    print("  cleanBranch ~= identityBranch: \(cleanBranch ~= identityBranch)") // true — same components
    print("  cleanBranch == identityBranch: (different types — == not defined across types)")
    print()

    // MARK: - Hash alignment: same morphism → same hash

    print("Hash alignment with ~= — all four hash identically:")
    print("  emailPath.hashValue  == emailPath2.hashValue: \(emailPath.hashValue == emailPath2.hashValue)")
    print("  emailPath.hashValue  == emailPath3.hashValue: \(emailPath.hashValue == emailPath3.hashValue)")
    print("  emailPath.hashValue  == emailPath4.hashValue: \(emailPath.hashValue == emailPath4.hashValue)")
    print()

    // MARK: - Extensional partial order (>=~, <=~, >~, <~)

    let blogRoot = #inductive(\Blog.self)
    let ownerPath = #inductive(\Blog.owner)
    let ownerPath2 = #inductive(\Blog.self.owner)

    print("Extensional partial order — prefix relation:")
    print()

    print("blogRoot (0 components) >=~ everything:")
    print("  blogRoot >=~ ownerPath:  \(blogRoot >=~ ownerPath)") // true
    print("  blogRoot >=~ ownerPath2: \(blogRoot >=~ ownerPath2)") // true — ownerPath ~= ownerPath2
    print("  blogRoot >=~ emailPath:  \(blogRoot >=~ emailPath)") // true
    print("  blogRoot >=~ emailPath3: \(blogRoot >=~ emailPath3)") // true
    print()

    print("ownerPath ~= ownerPath2 (same morphism — identity hop cut):")
    print("  ownerPath  ~=  ownerPath2: \(ownerPath ~= ownerPath2)") // true
    print("  ownerPath  >=~ ownerPath2: \(ownerPath >=~ ownerPath2)") // true (mutual)
    print("  ownerPath2 >=~ ownerPath:  \(ownerPath2 >=~ ownerPath)") // true (mutual)
    print("  ownerPath  >~  ownerPath2: \(ownerPath >~ ownerPath2)") // false — not strict
    print()

    print("ownerPath >=~ emailPath (prefix relation):")
    print("  ownerPath  >=~ emailPath:  \(ownerPath >=~ emailPath)") // true
    print("  ownerPath2 >=~ emailPath:  \(ownerPath2 >=~ emailPath)") // true — same morphism
    print("  ownerPath  >=~ emailPath3: \(ownerPath >=~ emailPath3)") // true
    print("  ownerPath2 >=~ emailPath3: \(ownerPath2 >=~ emailPath3)") // true
    print()

    print("Strict extensional order (>~ and <~):")
    print("  blogRoot  >~ ownerPath:   \(blogRoot >~ ownerPath)") // true
    print("  blogRoot  >~ emailPath:   \(blogRoot >~ emailPath)") // true
    print("  ownerPath >~ emailPath:   \(ownerPath >~ emailPath)") // true
    print("  ownerPath >~ ownerPath2:  \(ownerPath >~ ownerPath2)") // false — same morphism
    print("  emailPath <~ ownerPath:   \(emailPath <~ ownerPath)") // true
    print("  emailPath <~ blogRoot:    \(emailPath <~ blogRoot)") // true
    print("  emailPath <~ emailPath3:  \(emailPath <~ emailPath3)") // false — same morphism
    print()

    print("Practical use — change propagation robust to identity hops:")
    print("  emailPath  ~= emailPath3 (direct extensional check): \(emailPath ~= emailPath3)")
    print("  ownerPath  >=~ emailPath (owner is ancestor of email): \(ownerPath >=~ emailPath)")
    print("  ownerPath2 >=~ emailPath (same, via identity-laden path): \(ownerPath2 >=~ emailPath)")
    print("  ownerPath  >=~ emailPath3 (cross-type ancestor check):   \(ownerPath >=~ emailPath3)")
    print()
}
