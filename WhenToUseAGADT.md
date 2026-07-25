# When to Use a GADT (and the InductiveKeyPath Tools)

*Synthesized from a design discussion, July 2026.*

---

## The Question

When should a Swift programmer reach for the GADT-encoding tools in InductiveKeyPath
(i.e., `InductiveKeyPath`, `InductiveCasePath`, and their optic compositions) rather
than a plain existential or protocol-typed value?

A first attempt at a rule:

> Use the GADT tools whenever you find yourself creating:
>
> 1. An inductive (self-referential) type, **and**
> 2. An enum where the associated value of at least one case is an existential type.

Both conditions together accurately identify the core situation, but each is a proxy
rather than a root definition. Understanding *why* sharpens the rule.

---

## What GADTs Actually Are

A Generalized Algebraic Data Type is a type parameterized by one or more type variables
where **different constructors can specialize those type variables differently**, and
**pattern matching causes the compiler to refine the type** in each branch.

In Haskell this is native:

```haskell
data Expr a where
  Lit  :: Int  -> Expr Int
  Bool :: Bool -> Expr Bool
  Add  :: Expr Int -> Expr Int -> Expr Int
  If   :: Expr Bool -> Expr a -> Expr a -> Expr a
```

Matching on `Lit` tells the compiler `a ~ Int`; matching on `Bool` tells it `a ~ Bool`.
No cast needed — the type relationship is expressed statically.

Swift does not support this directly. The encoding workarounds are existentials and
phantom types, but both erase information the compiler should be tracking.

---

## Condition 1: Inductive Types

An inductive type is one defined in terms of itself (recursive). `InductiveKeyPath` is
inductive because a `Path<Root, Value>` is either:

- a `.leaf` (identity path), or
- a `.branch(keyPath: KeyPath<Root, Mid>, child: Path<Mid, Value>)`

The type parameter `Mid` must be threaded through the recursive step. Without a
GADT-style encoding, `Mid` disappears into an existential at the branch and cannot be
recovered without a cast.

**However**: condition 1 alone is not sufficient for GADTs in general. A simple linked
list is inductive but not a GADT — its type parameter is uniform across all constructors.
The condition is sufficient for the InductiveKeyPath tools' specific scope, but GADTs
arise in non-inductive contexts too (the `Expr` example above has no recursion).

---

## Condition 2: Existential in a Case

When you find yourself writing:

```swift
enum Optic {
    case lens(any LensProtocol)      // existential
    case prism(any PrismProtocol)    // existential
    case branch(any KeyPathProtocol) // existential
}
```

the existential is the Swift confession that you've lost type information you need.
The `Root` and `Value` type parameters of each step are gone; composition logic must
guess or cast to recover them.

**However**: condition 2 alone is also a proxy. The actual signal is not "existential
in a case" but "existential whose erased type parameters must be recovered by callers."
Compare:

```swift
// Fine — you genuinely don't need the concrete type downstream
case failure(any Error)

// Smell — Root/Value will be needed at the point of composition
case branch(any KeyPathProtocol)
```

The distinguishing test: **will a caller need to cast this value to a more specific type
in order to use it correctly?** If yes, the type should not have been erased.

---

## The Real Diagnostic: `as`, `as?`, `as!`

The most actionable code smell for "you should be using GADT tools here" is the
presence of type-cast expressions — `as`, `as?`, `as!` — whose purpose is to recover
a type relationship that the type system should have preserved statically.

This is precisely what Dave Abrahams argued in his WWDC 2015 talk
**"Protocol-Oriented Programming in Swift"** (Session 408, the "Crusty" talk):

> Reference: https://wwdcnotes.com/documentation/wwdc15-408-protocoloriented-programming-in-swift/

### The Crusty Example

Abrahams showed how class-based polymorphism silently destroys type relationships:

```swift
class Ordered {
    func precedes(_ other: Ordered) -> Bool { fatalError() }
}

class Number: Ordered {
    var value: Double
    override func precedes(_ other: Ordered) -> Bool {
        return value < (other as! Number).value  // ← THE SMELL
    }
}
```

The `as! Number` is a runtime confession. The signature accepted `Ordered` but the
implementation requires `Number`. The type relationship between `self` and `other`
— that they must be the *same* concrete type — was expressible but not expressed.

His fix uses a protocol with a `Self` requirement:

```swift
protocol Comparable {
    func <(lhs: Self, rhs: Self) -> Bool
}
```

Now the compiler enforces the relationship statically. No cast needed; the constraint
is in the type.

### The GADT Parallel

The situation in recursive optic types is structurally identical, just one level more
abstract:

| Crusty (class hierarchy) | GADT (recursive existential) |
|---|---|
| Accepted `Ordered`, needed concrete subtype | Accepted `any KeyPathProtocol`, needed `KeyPath<Root, Mid>` |
| Lost `Self` at the call site | Lost `Root`/`Mid`/`Value` at the branch |
| Recovery: `other as! Number` | Recovery: `element as! KeyPath<Root, Mid>` |
| Fix: protocol with `Self` | Fix: GADT encoding (InductiveKeyPath) |

Both create the same symptom — a cast that recovers, at runtime, a type relationship
that should have been preserved at compile time. Both represent the same underlying
failure: **widening a type at the point of storage beyond what the type system can
later narrow back without help from the programmer**.

---

## The Precise Rule

> Use GADT tools whenever a sum type's constructors need to **specialize the type
> parameters differently per case**, and you want **pattern matching to refine those
> types** rather than requiring a runtime cast.

The two original conditions map onto this as:

- **Condition 1 (inductive)**: the specialization must propagate across recursive steps —
  the type index threads through the self-reference.
- **Condition 2 (existential in a case)**: you've already reached for the Swift workaround,
  which means you've recognized the problem but chosen the wrong solution.

The `as?`/`as!` test is the most reliable early warning: every cast that isn't at a
true system boundary (JSON decoding, Obj-C interop, user input parsing) is a candidate
for "this type was erased and shouldn't have been."

---

## When Both Conditions Are Present (the Full Target Case)

When a type is **both** inductive **and** has cases carrying existentials whose type
parameters are needed downstream, you are precisely in the territory the InductiveKeyPath
tools address:

```swift
// Anti-pattern: loses Root/Mid/Value at every branch
indirect enum UntypedPath {
    case leaf
    case branch(any KeyPathProtocol, UntypedPath)  // ← composition will need casts
}

// GADT encoding: type indices preserved across recursion
enum InductiveKeyPath<Root, Value> {
    case leaf                                               // Root == Value
    case branch(KeyPath<Root, Mid>, InductiveKeyPath<Mid, Value>)  // Mid is tracked
}
```

The second form is not directly expressible in Swift (the existential `Mid` has to live
somewhere), which is exactly why the library exists: to provide the encoding machinery
that preserves these relationships and eliminates the downstream casts.

---

## When Only Condition 2 Is Present (Non-Inductive GADTs)

If you have a non-recursive sum type with type-indexed constructors (like `Expr a`),
the InductiveKeyPath tools in their current form may not directly apply — that's a
different GADT encoding problem. The `as?` smell still applies; the solution is
protocol `Self` requirements or phantom types rather than the inductive machinery.

---

## Summary

| Signal | What It Means |
|---|---|
| `as?` / `as!` not at a system boundary | Type relationship was lost; should have been preserved |
| Existential in a case whose type parameters callers need | Condition 2: GADT smell present |
| Self-referential type carrying those existentials | Conditions 1+2: reach for InductiveKeyPath tools |
| Non-recursive type with per-constructor type specialization | GADT needed but different encoding (protocol `Self`, phantom types) |

The unifying insight from Abrahams' Crusty talk: **the cast is the tax you pay for a
type system relationship you failed to express**. GADT tools, `Self` requirements, and
associated types are all mechanisms for eliminating that tax by making the relationship
part of the type.
