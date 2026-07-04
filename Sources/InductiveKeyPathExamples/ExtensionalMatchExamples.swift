import KeyPathAlgebra
@_spi(Internals) import InductiveKeyPath

/// Demonstrates extensional equality (~=) and the extensional partial order (>=~, <=~, >~, <~).
///
/// Intensional equality (==): two values are equal if they are the same type AND have
/// the same structure hop-for-hop. Identity (\.self) hops are structural and make paths unequal.
///
/// Extensional equality (~=): two paths are equal if they represent the same morphism —
/// the same cut-eliminated component sequence — regardless of how they were constructed.
/// Identity hops vanish; two independently constructed paths to the same destination via
/// the same real hops always compare as ~= equal, even when their Swift types differ.
///
/// The extensional partial order (>=~ etc.) applies the same cut-elimination logic to the
/// prefix relation. A path with identity hops interspersed orders identically to the clean
/// equivalent.
public func runExtensionalMatchExamples() {
    print("=== Extensional Equality (~=) and Partial Order (>=~, <=~, >~, <~) ===")
    print()

    // MARK: - The four paths from the user's motivating example
    //
    // All four represent the morphism Blog → String via owner → profile → contact → email.
    // They differ only in identity (\.self) hops inserted at various positions.
    //
    //   emailPath  Next=Author  — clean, no identity hops
    //   emailPath2 Next=Author  — identity hops in middle (same Swift type, different structure)
    //   emailPath3 Next=Blog    — leading identity hop    (different Swift type!)
    //   emailPath4 Next=Blog    — identity hops throughout (different Swift type, most verbose)

    let emailPath:  InductiveKeyPath<Blog, Author, String> =
        #inductive(\Blog.owner.profile.contact.email)

    let emailPath2: InductiveKeyPath<Blog, Author, String> =
        #inductive(\Blog.owner.self.profile.self.contact.self.email)

    let emailPath3: InductiveKeyPath<Blog, Blog,   String> =
        #inductive(\Blog.self.owner.profile.contact.email)

    let emailPath4: InductiveKeyPath<Blog, Blog,   String> =
        #inductive(\Blog.self.owner.self.profile.self.contact.self.email)

    print("The four paths and their component sequences after cut-elimination:")
    print("  emailPath  (Next=Author): \(emailPath.componentKeyPaths.count) components")
    print("  emailPath2 (Next=Author): \(emailPath2.componentKeyPaths.count) components (identity hops in middle)")
    print("  emailPath3 (Next=Blog):   \(emailPath3.componentKeyPaths.count) components (leading identity)")
    print("  emailPath4 (Next=Blog):   \(emailPath4.componentKeyPaths.count) components (identity throughout)")
    print()

    // MARK: - Intensional equality (==): structure matters

    print("Intensional equality (==) — same type AND same structure:")
    // emailPath and emailPath2 share a type but differ structurally (identity branch nodes)
    print("  emailPath  == emailPath2: \(emailPath  == emailPath2)")   // false — different structure
    // emailPath3 and emailPath4 share a type but differ structurally
    print("  emailPath3 == emailPath4: \(emailPath3 == emailPath4)")   // false — different structure
    // emailPath and emailPath3 are different Swift types — == cannot be called across types
    print("  (emailPath and emailPath3 are different Swift types — == is not defined across types)")
    print()

    // MARK: - Extensional equality (~=): only the morphism matters

    print("Extensional equality (~=) — same morphism after cut-elimination:")
    print("  emailPath  ~= emailPath2: \(emailPath  ~= emailPath2)")   // true
    print("  emailPath  ~= emailPath3: \(emailPath  ~= emailPath3)")   // true — cross-type!
    print("  emailPath  ~= emailPath4: \(emailPath  ~= emailPath4)")   // true
    print("  emailPath2 ~= emailPath3: \(emailPath2 ~= emailPath3)")   // true
    print("  emailPath2 ~= emailPath4: \(emailPath2 ~= emailPath4)")   // true
    print("  emailPath3 ~= emailPath4: \(emailPath3 ~= emailPath4)")   // true
    print()

    // MARK: - Hash alignment: same morphism → same hash

    print("Hash alignment with ~= — all four hash identically:")
    print("  emailPath.hashValue  == emailPath2.hashValue: \(emailPath.hashValue == emailPath2.hashValue)")
    print("  emailPath.hashValue  == emailPath3.hashValue: \(emailPath.hashValue == emailPath3.hashValue)")
    print("  emailPath.hashValue  == emailPath4.hashValue: \(emailPath.hashValue == emailPath4.hashValue)")
    print()

    // MARK: - Extensional partial order (>=~, <=~, >~, <~)
    //
    // A path P is an extensional superpath (>=~) of Q if P's cut-eliminated component
    // sequence is a prefix of Q's. This holds across different Next types.
    //
    // Paths used below:
    //   ownerPath  = \Blog.owner                        (1 component, Next=Never)
    //   ownerPath2 = \Blog.self.owner                   (same morphism, Next=Blog — different type)
    //   emailPath  = \Blog.owner.profile.contact.email  (4 components, Next=Author)
    //   emailPath3 = \Blog.self.owner.profile...email   (same morphism, Next=Blog — different type)
    //   blogRoot   = \Blog.self                         (0 components — maximum element)

    let blogRoot:   InductiveKeyPath<_, Never, _>   = #inductive(\Blog.self)
    let ownerPath:  InductiveKeyPath<_, Never, _>  = #inductive(\Blog.owner)
    let ownerPath2: InductiveKeyPath<_, Blog,  _>  = #inductive(\Blog.self.owner)

    print("Extensional partial order — prefix relation across Next types:")
    print()

    // blogRoot (identity, 0 components) is extensional superpath of everything
    print("blogRoot (0 components) >=~ everything:")
    print("  blogRoot >=~ ownerPath:  \(blogRoot  >=~ ownerPath)")    // true
    print("  blogRoot >=~ ownerPath2: \(blogRoot  >=~ ownerPath2)")   // true — ownerPath ~= ownerPath2
    print("  blogRoot >=~ emailPath:  \(blogRoot  >=~ emailPath)")    // true
    print("  blogRoot >=~ emailPath3: \(blogRoot  >=~ emailPath3)")   // true
    print()

    // ownerPath and ownerPath2 represent the same morphism — mutual extensional superpaths
    print("ownerPath ~= ownerPath2 (same morphism, different Next types):")
    print("  ownerPath  ~=  ownerPath2: \(ownerPath  ~= ownerPath2)")  // true
    print("  ownerPath  >=~ ownerPath2: \(ownerPath  >=~ ownerPath2)") // true (mutual)
    print("  ownerPath2 >=~ ownerPath:  \(ownerPath2 >=~ ownerPath)")  // true (mutual)
    print("  ownerPath  >~  ownerPath2: \(ownerPath  >~ ownerPath2)")  // false — not strict
    print()

    // ownerPath is extensional superpath of emailPath (it's a prefix)
    print("ownerPath >=~ emailPath (prefix relation, cross-Next):")
    print("  ownerPath  >=~ emailPath:  \(ownerPath  >=~ emailPath)")  // true
    print("  ownerPath2 >=~ emailPath:  \(ownerPath2 >=~ emailPath)")  // true — same morphism
    print("  ownerPath  >=~ emailPath3: \(ownerPath  >=~ emailPath3)") // true
    print("  ownerPath2 >=~ emailPath3: \(ownerPath2 >=~ emailPath3)") // true
    print()

    // Strict ordering
    print("Strict extensional order (>~ and <~):")
    print("  blogRoot  >~ ownerPath:   \(blogRoot  >~ ownerPath)")    // true — strictly shorter prefix
    print("  blogRoot  >~ emailPath:   \(blogRoot  >~ emailPath)")    // true
    print("  ownerPath >~ emailPath:   \(ownerPath >~ emailPath)")    // true
    print("  ownerPath >~ ownerPath2:  \(ownerPath >~ ownerPath2)")   // false — same morphism
    print("  emailPath <~ ownerPath:   \(emailPath <~ ownerPath)")    // true
    print("  emailPath <~ blogRoot:    \(emailPath <~ blogRoot)")     // true
    print("  emailPath <~ emailPath3:  \(emailPath <~ emailPath3)")   // false — same morphism
    print()

    // MARK: - Practical use: observers with identity-hop paths in the registry

    // An observer table may hold paths constructed with or without identity hops.
    // With extensional operators, the registry lookup is robust to construction style.
    // Here both emailPath (Next=Author) and emailPath3 (Next=Blog) represent the
    // same 4-hop morphism — ~= confirms they should trigger the same observers.
    print("Practical use — change propagation robust to identity hops:")
    print("  emailPath  ~= emailPath3 (direct extensional check): \(emailPath  ~= emailPath3)")
    print("  ownerPath  >=~ emailPath (owner is ancestor of email): \(ownerPath >=~ emailPath)")
    print("  ownerPath2 >=~ emailPath (same, via identity-laden path): \(ownerPath2 >=~ emailPath)")
    print("  ownerPath  >=~ emailPath3 (cross-Next ancestor check):   \(ownerPath >=~ emailPath3)")
    print()
}
