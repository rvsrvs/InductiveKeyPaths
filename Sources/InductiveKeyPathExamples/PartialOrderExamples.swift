import KeyPathAlgebra
@_spi(Internals) import InductiveKeyPath

/// Demonstrates the superpath / subpath partial order and its practical use.
///
/// Paths from the same root form a forest under the prefix relation:
/// shorter paths (fewer components) are superpaths of longer paths that
/// share their prefix. The identity path (\\Root.self, zero components)
/// is the maximum element — a superpath of every path from that root.
///
/// Practical application: when a deep property changes, every observer
/// registered on an ancestor path must also be re-evaluated. isSuperpath
/// identifies exactly those ancestors.
public func runPartialOrderExamples() {
    print("=== Partial Order: isSuperpath / isSubpath ===")
    print()

    // A family of paths rooted at Blog, ranging from the identity to a 3-hop leaf.
    //
    //   root     = \Blog.self                        (0 components — maximum element)
    //   featured = \Blog.featured                    (1 component)
    //   engPath  = \Blog.featured.engagement         (2 components)
    //   views    = \Blog.featured.engagement.views   (3 components)
    //   likes    = \Blog.featured.engagement.likes   (3 components — sibling of views)
    //   owner    = \Blog.owner                       (1 component — different branch)
    //
    let root:     InductiveKeyPath<_, Never, _>       = #inductive(\Blog.self)
    let featured: InductiveKeyPath<_, Never, _>       = #inductive(\Blog.featured)
    let engPath:  InductiveKeyPath<_, Post, _>        = #inductive(\Blog.featured.engagement)
    let views:    InductiveKeyPath<_, Post, _>        = #inductive(\Blog.featured.engagement.views)
    let likes:    InductiveKeyPath<_, Post, _>        = #inductive(\Blog.featured.engagement.likes)
    let owner:    InductiveKeyPath<_, Never, _>       = #inductive(\Blog.owner)

    // MARK: isSuperpath — the prefix relation

    print("isSuperpath (longer >= shorter in the tree):")
    print("  root >= featured:  \(root >= featured)")           // true
    print("  root >= views:     \(root >= views)")               // true
    print("  featured >= engPath: \(featured >= engPath)")        // true
    print("  featured >= views:   \(featured >= views)")          // true
    print("  engPath >= views:    \(engPath >= views)")           // true
    print("  featured >= owner:   \(featured >= owner)")          // false — different branch
    print("  views >= likes:      \(views >= likes)")             // false — siblings
    print()

    // MARK: isSubpath — the inverse relation

    print("isSubpath (shorter <= longer in the tree):")
    print("  views <= engPath:  \(views <= engPath)")            // true
    print("  views <= featured: \(views <= featured)")           // true
    print("  views <= root:     \(views <= root)")               // true
    print("  views <= owner:    \(views <= owner)")              // false
    print("  views <= likes:    \(views <= likes)")              // false — siblings
    print()

    // MARK: Strict operators

    print("Strict operators (> and <):")
    print("  root > featured:  \(root > featured)")              // true
    print("  root > views:     \(root > views)")                 // true
    print("  featured > views: \(featured > views)")             // true
    print("  featured > featured: \(featured > featured)")       // false — not strict
    print("  views < featured: \(views < featured)")             // true
    print("  views < views:    \(views < views)")                // false — not strict
    print()

    // MARK: Reflexivity — every path is its own superpath and subpath

    print("Reflexivity:")
    print("  root     >= root:     \(root >= root)")
    print("  featured >= featured: \(featured >= featured)")
    print("  views    >= views:    \(views >= views)")
    print()

    // MARK: Transitivity

    print("Transitivity — root >= featured, featured >= views, so root >= views:")
    print("  root >= featured: \(root >= featured)")
    print("  featured >= views:\(featured >= views)")
    print("  root >= views:    \(root >= views)  <- follows by transitivity")
    print()

    // MARK: Practical use — change propagation

    // When `views` changes, find every registered path that must be re-evaluated.
    // A registered path needs re-evaluation iff it is a superpath of the changed path —
    // i.e., it monitors something that contains views in its subtree.
    let changed = views

    print("Registered paths that must be re-evaluated when 'views' changes:")
    for (label, isSup) in [
        ("root",     root.isSuperpath(of: changed)),
        ("featured", featured.isSuperpath(of: changed)),
        ("engPath",  engPath.isSuperpath(of: changed)),
        ("views",    views.isSuperpath(of: changed)),    // reflexive — the changed path itself
        ("likes",    likes.isSuperpath(of: changed)),    // sibling — not a superpath
        ("owner",    owner.isSuperpath(of: changed)),    // different branch
    ] {
        let mark = isSup ? "✓" : "✗"
        print("  \(mark) \(label)")
    }
    print()

    // MARK: componentKeyPaths — the structural basis of the order

    print("componentKeyPaths confirms the prefix relationship:")
    print("  root:     \(root.componentKeyPaths)")
    print("  featured: \(featured.componentKeyPaths.count) component(s)")
    print("  engPath:  \(engPath.componentKeyPaths.count) component(s)")
    print("  views:    \(views.componentKeyPaths.count) component(s)")
    print()
}
