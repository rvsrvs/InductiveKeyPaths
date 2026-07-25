import InductiveKeyPath
import TypeFamilies

// MARK: - @GADT — Worked Example: composing KeyPaths with a user-defined GADT

//
// The headline use case for `@GADT`: a user builds their *own* typed, multi-hop key-path family —
// the same shape the library dogfoods onto `InductiveKeyPath.{Leaf,Branch}`, but written here from
// scratch as a standalone example. A `leaf` stores a single `KeyPath<Root, Value>`; a `branch`
// stores a first hop `KeyPath<Root, Next>` and a recursive tail. Because each hop's endpoint type is
// pinned by the generic tail (`Branch<Root, Next, Tail>` where `Tail.Root == Next`), the whole route
// is a statically-typed spine — the compiler rejects a mis-joined hop, and the composed
// `KeyPath<Root, Value>` falls out for free.
//
// From the bare `Signature` case list below, `@GADT` generates, into the `Route` namespace:
//   • `Route.Induction`  — the family bound (refines the `operations:` protocol `PathComposing`)
//   • `Route.Match`      — a `Sendable` discriminator enum (`.leaf` / `.branch`)
//   • `Route.Visitor`    — an open double-dispatch protocol
//   • `Route.Leaf<Root, Value>` and `Route.Branch<Root, Next, Tail>` — the case structs, each with a
//     public memberwise `init` and its `match`/`fold`/`accept` wired
//

// MARK: - Operations protocol (the eliminator surface)

/// The single domain operation this family exposes: the fully-composed key path from `Root` to
/// `Value`. `@GADT(operations:)` makes the generated `Route.Induction` refine this protocol, so every
/// case struct — and every typed tail reached through the generic slot — offers `keyPath`. The
/// composition is expressed once per case: a `leaf` *is* its stored key path; a `branch` prepends its
/// first hop to the tail's composed key path via `KeyPath.appending(path:)`.
public protocol PathComposing {
    /// The route's origin type.
    associatedtype Root
    /// The route's destination type. Unifies with the generated `Induction.Value`.
    associatedtype Value
    /// The single `KeyPath<Root, Value>` obtained by composing every hop of the route.
    var keyPath: KeyPath<Root, Value> { get }
}

// MARK: - The ADT spec

/// Caseless namespace enum holding the generated key-path-route scaffolding.
public enum Route {
    /// The ADT spec: a bare case list. A `leaf` is a single property access from `Root` to `Value`; a
    /// `branch` is a first access from `Root` to an intermediate `Next`, followed by the recursive
    /// tail (marked `Inductive<Next, Value>`, which `@GADT` lifts to `Branch<Root, Next, Tail>` with
    /// `Tail.Root == Next` and `Tail.Value == Value`).
    @GADT(namespace: Route.self, operations: PathComposing.self)
    public enum Signature<Root, Next, Value> {
        case leaf(step: KeyPath<Root, Value>)
        case branch(step: KeyPath<Root, Next>, tail: Inductive<Next, Value>)
    }
}

// MARK: - Domain semantics on the generated structs

// `@GADT` generates the structs and their `match`/`fold`/`accept`; you write only these extensions.
// The composition recurses through the tail's *typed* `keyPath` — no `AnyKeyPath`, no runtime cast.

public extension Route.Leaf {
    var keyPath: KeyPath<Root, Value> {
        step
    }
}

public extension Route.Branch {
    var keyPath: KeyPath<Root, Value> {
        step.appending(path: tail.keyPath)
    }
}

// MARK: - A small model to route over

private struct Company {
    let headquarters: Address
}

private struct Address {
    let city: City
}

private struct City {
    let name: String
}

// MARK: - Driver

/// Builds the route `Company → headquarters → city → name` from three individual `KeyPath` hops,
/// then reads the single composed `KeyPath<Company, String>` back off the generated family.
public func runKeyPathRouteExample() {
    print("=== @GADT — Worked Example: composing KeyPaths ===")
    print()

    // Build Company → Address → City → String by joining three typed hops. The static type of
    // `route` is the whole spine:
    //   Route.Branch<Company, Address, Route.Branch<Address, City, Route.Leaf<City, String>>>
    let route = Route.Branch(
        step: \Company.headquarters,
        tail: Route.Branch(
            step: \Address.city,
            tail: Route.Leaf(step: \City.name)
        )
    )

    // 1. The composed key path — a single `KeyPath<Company, String>` assembled by the operations
    //    protocol recursing along the typed rails.
    let composed: KeyPath<Company, String> = route.keyPath

    // Apply it to a concrete value.
    let acme = Company(headquarters: Address(city: City(name: "Portland")))
    print("composed: \(composed)")
    print("value:    \(acme[keyPath: composed])")

    // 2. `Match` discriminator — a plain Sendable enum for a quick structural tag.
    print("root tag: \(route.match)")
    print()
}
