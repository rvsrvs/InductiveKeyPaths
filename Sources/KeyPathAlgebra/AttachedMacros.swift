// MARK: - @Inductive (attached)

/// Generates a flat `DependentTypes, InductiveTypes, OpticPathTypes, LensTypes` conformance
/// extension for the attached struct. The full key path becomes `value` and `step`; `components`
/// is a single-element array (the struct is an atomic leaf for path algebra).
///
///     @Inductive(keyPath: \Company.division.region.hub.city)
///     public struct HubCity {}
///
/// The key path literal must have an explicit root type.
/// Can only be applied to a struct.
@attached(
    extension,
    conformances: DependentTypes,
    InductiveTypes,
    OpticPathTypes,
    LensTypes,
    names: named(value),
    named(next),
    named(Root),
    named(step),
    named(components),
    named(Predecessor),
    named(Next),
    named(Value)
)
public macro Inductive<Root, Value>(
    keyPath: KeyPath<Root, Value>
) = #externalMacro(module: "InductiveKeyPathMacros", type: "InductiveAttachedMacro")

/// Generates a `DependentTypes, InductiveTypes, OpticPathTypes, LensTypes` conformance for the
/// outer struct **and** a fully-typed nested struct hierarchy — one named struct per hop — each
/// itself conforming to all four protocols with its own prefix `value` KeyPath, `step`, and
/// `components`.
///
/// The root type can be supplied either inline in the key path literal or as an explicit
/// generic argument:
///
///     // Rooted form — root type in the key path:
///     @Inductive(rootKeyPath: \Company.division.region.hub)
///     public struct CompanyToHub {}
///
///     // Generic form — root type as a type argument, relative key path:
///     @Inductive<Company>(rootKeyPath: \.division.region.hub)
///     public struct CompanyToHub {}
///
/// The outer struct is the root node of the hierarchy (`value = \Root.self`, `components = []`).
/// Each nested struct carries `step` (single-hop KeyPath from its parent's Value) and
/// `components` (accumulated per-hop AnyKeyPath array from Root to that node).
///
/// Intermediate struct names are derived by converting each key path component to
/// UpperCamelCase (`division` → `Division`, `hubCity` → `HubCity`).
///
/// Can only be applied to a struct.
@attached(member, names: named(Root), arbitrary)
@attached(
    extension,
    conformances: DependentTypes,
    InductiveTypes,
    OpticPathTypes,
    LensTypes,
    names: named(value),
    named(next),
    named(keyPath),
    named(step),
    named(components),
    named(Predecessor),
    named(Next),
    named(Value)
)
public macro Inductive<Root, Value>(
    rootKeyPath: KeyPath<Root, Value>
) = #externalMacro(module: "InductiveKeyPathMacros", type: "InductiveAttachedMacro")

/// Generic form: supply `Root` as a type argument and use a relative key path.
/// Equivalent to the rooted form above; the compiler binds the type argument
/// to `Root` so the relative key path `\.foo` is typed as `PartialKeyPath<Root>`.
///
///     @Inductive<Company>(rootKeyPath: \.division.region.hub)
///     public struct CompanyToHub {}
///
/// Can only be applied to a struct.
@attached(member, names: named(Root), arbitrary)
@attached(
    extension,
    conformances: DependentTypes,
    InductiveTypes,
    OpticPathTypes,
    LensTypes,
    names: named(value),
    named(next),
    named(keyPath),
    named(step),
    named(components),
    named(Predecessor),
    named(Next),
    named(Value)
)
public macro Inductive<Root>(
    rootKeyPath: PartialKeyPath<Root>
) = #externalMacro(module: "InductiveKeyPathMacros", type: "InductiveAttachedMacro")

/// Same as `Inductive(rootKeyPath:)` but with explicit names for every struct in the
/// generated hierarchy, including the leaf.  `names` must contain exactly as many entries
/// as there are key path components (one per hop).
///
///     @Inductive(rootKeyPath: \Company.division.region.hub, names: ["Div", "Reg", "Hub"])
///     public struct CompanyToHub {}
///
/// Can only be applied to a struct.
@attached(member, names: named(Root), arbitrary)
@attached(
    extension,
    conformances: DependentTypes,
    InductiveTypes,
    OpticPathTypes,
    LensTypes,
    names: named(value),
    named(next),
    named(keyPath),
    named(step),
    named(components),
    named(Predecessor),
    named(Next),
    named(Value)
)
public macro Inductive<Root, Value>(
    rootKeyPath: KeyPath<Root, Value>,
    names: [String]
) = #externalMacro(module: "InductiveKeyPathMacros", type: "InductiveAttachedMacro")

/// Generic form of `Inductive(rootKeyPath:names:)`: supply `Root` as a type argument
/// and use a relative key path with explicit struct names.
///
///     @Inductive<Company>(rootKeyPath: \.division.region.hub, names: ["Div", "Reg", "Hub"])
///     public struct CompanyToHub {}
///
/// Can only be applied to a struct.
@attached(member, names: named(Root), arbitrary)
@attached(
    extension,
    conformances: DependentTypes,
    InductiveTypes,
    OpticPathTypes,
    LensTypes,
    names: named(value),
    named(next),
    named(keyPath),
    named(step),
    named(components),
    named(Predecessor),
    named(Next),
    named(Value)
)
public macro Inductive<Root>(
    rootKeyPath: PartialKeyPath<Root>,
    names: [String]
) = #externalMacro(module: "InductiveKeyPathMacros", type: "InductiveAttachedMacro")
