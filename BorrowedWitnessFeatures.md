# BorrowedWitness — Feature Coverage & Upgrade Plan

> **Status (0.2.10 — Plan 2.10):** All sections §0.1–§10 except `async` are now fully
> implemented. The quick-reference table below reflects the post-Plan-2.10 state.
> `async` function requirements remain deferred by design (see §10 and Non-Goals in
> Plan 2.10).

This document catalogues every Swift protocol feature and whether `@BorrowedWitness`
currently handles it, then provides enough detail to plan an upgrade of
`Sources/OpticsMacros/BorrowedWitnessMacro.swift`.

---

## §0. Architectural prerequisites — `~Escapable` and `MutableRef`

**This section gates most of the work below.** The features in §1–§10 were listed
against the current implementation. Several cannot be made sound without first
completing the two architectural prerequisites described here.

### §0.1 The original design intent (GADTImplementationNotes §7)

The design document specified the borrowed witness as `~Escapable & ~Copyable`:

```swift
// VTable — unchanged from current implementation
struct _InductiveKeyPathElementVTable<Root, Value> {
    let keyPath:            (UnsafeRawPointer) -> KeyPath<Root, Value>
    let componentKeyPaths:  (UnsafeRawPointer) -> [String]
}

// Witness — fat pointer, ~Escapable & ~Copyable
struct BorrowedInductiveKeyPathElement<Root, Value>: ~Escapable, ~Copyable {
    private let _ptr: UnsafeRawPointer
    private let _vtable: _InductiveKeyPathElementVTable<Root, Value>
}
```

The **current implementation** (Plan 2.9) omits `~Escapable`:

```swift
struct BorrowedInductiveKeyPathElement<Root, Value>: ~Copyable {  // ← missing ~Escapable
```

This was explicitly deferred: _"`~Escapable` deferred to Plan 2.10 pending Package.swift
approval."_ The vtable slot signatures (`(UnsafeRawPointer) -> T`) are correct and do
not change — the `UnsafeRawPointer` is intentional type erasure that allows one vtable
struct to serve all conformers of the protocol.

### §0.2 Why `~Copyable` alone is insufficient

`~Copyable` prevents copying. It does **not** prevent escape. An `@escaping` closure
can take a `consuming` move of a `~Copyable` value and carry it out of
`withBorrowedWitness`. Once escaped, `_ptr` points to a stack frame that has
returned — a dangling pointer with undefined behaviour.

`~Escapable` (SE-0446, Swift 6.2) is the compiler-enforced lifetime constraint that
closes this hole: the witness cannot outlive the scope created by `withBorrowedWitness`.
This is the "NonEscapable" in the user's framing — the defining property of the witness
is `~Escapable` (lifetime-scoped); `~Copyable` is a companion constraint. The type
can keep the `Borrowed` prefix; the architectural term clarifies intent.

### §0.3 SE-0519 `Ref`/`MutableRef` (Swift 6.4) — prerequisite for §9

SE-0519 (Swift 6.4) introduces two stdlib types:

| Type | Constraints | Semantics |
|---|---|---|
| `Ref<Value>` | `Copyable & ~Escapable` | Shared (read-only) borrow |
| `MutableRef<Value>` | `~Copyable & ~Escapable` | Exclusive (mutable) borrow — `inout` |

These are not used inside the vtable slots (which stay `UnsafeRawPointer`-based for type
erasure). They appear at the **entry-point boundary** — in `withBorrowedWitness` and in
the new `withMutableBorrowedWitness` — as the safe, lifetime-scoped backing type:

```swift
// Read-only entry point (Plan 2.10: add ~Escapable; Ref available post-SE-0519)
extension P {
    func withBorrowedWitness<R>(_ body: (borrowing BorrowedP<Root, Value>) -> R) -> R {
        // withUnsafePointer today; withRef(to:) post-SE-0519
        withUnsafePointer(to: self) { ptr in
            let vtable = PVTable<Root, Value>(...)
            let bw = BorrowedP(_ptr: UnsafeRawPointer(ptr), _vtable: vtable)
            return body(bw)
        }
    }
}

// Mutable entry point (§9, requires MutableRef / SE-0519)
extension P {
    mutating func withMutableBorrowedWitness<R>(
        _ body: (borrowing MutableBorrowedP<Root, Value>) -> R
    ) -> R {
        // withMutableRef(to: &self) is the SE-0519 form;
        // withUnsafeMutablePointer(to: &self) is the current-Swift fallback
        withUnsafeMutablePointer(to: &self) { ptr in
            let vtable = PMutableVTable<Root, Value>(...)
            // MutableBorrowedP wraps the mutable pointer — this is "wrapped in a MutableRef"
            let mbw = MutableBorrowedP(_ptr: UnsafeMutableRawPointer(ptr), _vtable: vtable)
            return body(mbw)
        }
    }
}
```

`MutableBorrowedP` is the generated mutable peer of `BorrowedP`. It is `~Copyable &
~Escapable`, holds an `UnsafeMutableRawPointer` (or `MutableRef<Self>` post-SE-0519),
and its vtable carries both getter and setter slots:

```swift
struct PMutableVTable<Root, Value> {
    let getFoo: (UnsafeMutableRawPointer) -> T
    let setFoo: (UnsafeMutableRawPointer, T) -> Void
}

struct MutableBorrowedP<Root, Value>: ~Copyable, ~Escapable {
    private let _ptr: UnsafeMutableRawPointer
    private let _vtable: PMutableVTable<Root, Value>

    var foo: T {
        get { _vtable.getFoo(_ptr) }
        set { _vtable.setFoo(_ptr, newValue) }
    }
}
```

### §0.5 The `BorrowedWitnessProviding` base is `~Copyable & ~Escapable` _(Plan 3.1, `0.3.1`)_

§0.1–§0.3 describe the _witness_ (`BorrowedP` / `MutableBorrowedP`) as `~Copyable & ~Escapable`;
that is unchanged. Plan 3.1 additionally re-founds the **provider base** — the protocol every
`@GADT(witness: .borrowed)`-generated `Induction` refines — as `~Copyable & ~Escapable`. In the
shipping library this base is `BorrowedWitnessProviding` (read) and its setter-side mirror
`MutableBorrowedWitnessProviding` (write), both in `Sources/TypeFamilies/InductiveMarker.swift`.

This repeals Plan 2.14 OQ1 finding #2, which had pinned the base as `Copyable`, reasoning that
`withUnsafePointer(to: self)` "cannot copy" a `~Copyable` borrowed `self`. That finding was
recorded against `.none` families that never use `.borrowed`, so the constraint never applied to
the mode it was recorded against. Widening the base to `~Copyable & ~Escapable` is
backward-compatible: a `Copyable & Escapable` conformer still conforms to a suppressed-form base,
so the shipping `.none` families are untouched, while the `.borrowed` families gain the freedom to
be non-copyable.

The `withBorrowedWitness` / `withMutableBorrowedWitness` defaults pin a `borrowing self`
(respectively an exclusive `&self`) via the `~Copyable`-generalized `withUnsafePointer(to:)` /
`withUnsafeMutablePointer(to:)` overloads, so no copy is required. Neither overload has a
`~Escapable`-receiver form, so each default is constrained to `Self: ~Copyable` — exactly the shape
of a `.borrowed`-generated case struct (Plan 3.1 D6: `~Copyable` and Escapable, hence returnable and
pinnable). The `~Escapable` region-scoping rides on the witness the default hands back, never on
`self`. The mutable witness's setter slots are therefore `nonmutating set` (they mutate through the
witness's `let` raw pointer, not its own storage), so they remain callable on the `borrowing`
witness the default passes to `body` — SE-0519 `MutableRef` semantics.

### §0.4 Dependency map

| Section | Needs `~Escapable` (§0.1–§0.2) | Needs `MutableRef`/`MutableBorrowedP` (§0.3) |
|---|---|---|
| §1 Non-generic functions | Yes | No |
| §2 Subscripts (get-only) | Yes | No |
| §2 Subscripts (get-set) | Yes | Yes |
| §3 `init` diagnostic | No — diagnostic only | No |
| §4 Static var diagnostic | No — diagnostic only | No |
| §5 Inheritance diagnostic | No — diagnostic only | No |
| §6 `associatedtype` constraints | No — syntactic | No |
| §7 `associatedtype` defaults | No — syntactic | No |
| §8 Protocol `where` clause | No — syntactic | No |
| §9 Mutable `get set` properties | Yes | Yes |
| §10 `throws`/`async` effects | Yes | No |

Sections §3–§8 are safe to implement now against the current
`UnsafeRawPointer + ~Copyable` base. All others should wait for, or be
designed alongside, Plan 2.10.

---

## Quick-reference table

| Protocol feature | Handled? | Behaviour |
|---|---|---|
| `associatedtype Foo` (name only) | Yes | Becomes unconstrained generic param |
| `associatedtype Foo: Constraint` | **Yes (Plan 2.10)** | Propagated to `VTable` and `BorrowedP` generic params |
| `associatedtype Foo = Default` | **Yes (Plan 2.10)** | Emitted as generic parameter default |
| `var foo: T { get }` (instance) | Yes | Full vtable slot |
| `var foo: T { get set }` | **Yes (Plan 2.10)** | `MutableBorrowedP` + `withMutableBorrowedWitness` |
| `static var foo: T { get }` | **Diagnostic — note (Plan 2.10)** | Note emitted; excluded from vtable |
| Non-generic `func f(...) -> T` | **Yes (Plan 2.10)** | Full vtable slot + forwarding method with labels |
| `func f(...) throws -> T` | **Yes (Plan 2.10)** | `throws` vtable slot + `throws` forwarding method |
| `func f(...) async -> T` | **Diagnostic — error (Plan 2.10)** | Error: `withBorrowedWitness` is synchronous |
| Generic `func f<R>(...)` | Compile-time note | Skipped with note |
| `subscript(k: K) -> V` (get-only) | **Yes (Plan 2.10)** | Full vtable slot |
| `subscript(k: K) -> V` (get set) | **Yes (Plan 2.10)** | Two vtable slots via `MutableBorrowedP` |
| `init(...)` | **Diagnostic — error (Plan 2.10)** | Error: incompatible with vtable pattern |
| Protocol inheritance (`Q: P`) | **Diagnostic — note (Plan 2.10)** | Note: requirements not collected; apply `@BorrowedWitness` separately |
| Protocol `where` clause | **Yes (Plan 2.10)** | Propagated to generated structs; `Self`-based requirements emit note |
| `~Escapable` on witness structs | **Yes (Plan 2.10)** | `BorrowedP: ~Copyable, ~Escapable` (was `~Copyable` only in Plan 2.9) |
| Access level propagation | Yes | `public`/`package`/`open` forwarded |

---

## Detailed analysis and upgrade plan per feature

### 1. Non-generic function requirements — silently skipped

**Current behaviour**

`collectPropertyRequirements` iterates only `VariableDeclSyntax`. A `FunctionDeclSyntax`
without a `genericParameterClause` is silently ignored: no vtable slot and no diagnostic.
Generic functions (`fold<R>`, `accept<V>`) at least emit a compile-time note; non-generic
functions get nothing, making the omission invisible to users.

**Impact on library protocols**

`InductiveCasePathElement` has three non-generic function requirements that are currently
invisible to the macro:

```swift
func isEqual(to other: any InductiveCasePathElement<Root, Value>) -> Bool
func preview(_ root: Root) -> Value?
func review(_ value: Value) -> Root
```

`BorrowedInductiveCasePathElement` today silently lacks all three.

**Upgrade plan**

1. In `collectPropertyRequirements`, also enumerate `FunctionDeclSyntax` members where
   `genericParameterClause == nil`.

2. Introduce a parallel `FunctionRequirement` alongside `PropertyRequirement`:

   ```swift
   struct FunctionRequirement {
       let name: String
       let parameters: [(label: String?, name: String, type: String)]
       let returnType: String  // "Void" if absent
   }
   ```

3. Generate a vtable slot per function requirement as a closure whose first argument is
   the opaque pointer and remaining arguments match the function's parameter types
   (labels are erased at the closure level — labels only appear on the forwarding method):

   ```swift
   // vtable slot
   let isEqual: (UnsafeRawPointer, any InductiveCasePathElement<Root, Value>) -> Bool
   // Borrowed struct forwarding method
   func isEqual(to other: any InductiveCasePathElement<Root, Value>) -> Bool {
       _vtable.isEqual(_ptr, other)
   }
   // withBorrowedWitness vtable init
   isEqual: { ptr, other in
       UnsafePointer<Self>(OpaquePointer(ptr)).pointee.isEqual(to: other)
   }
   ```

4. Argument labels on the forwarding method are reconstructed from the parsed parameter
   list; the closure slot uses positional arguments only.

5. Emit a note (`.note` severity, like generic functions) listing each included non-generic
   function, so users can audit what ended up in the vtable.

6. Reject (with an error) any function with `inout` parameters, `throws`, `async`, or
   `rethrows` — these require separate handling (see §10).

---

### 2. Subscript requirements — silently skipped

**Current behaviour**

`SubscriptDeclSyntax` is never visited. A `subscript(key: K) -> V { get }` requirement is
silently absent from the vtable and `BorrowedP`.

**Impact on library protocols**

Neither current library protocol uses subscripts, so this is low-priority.

**Upgrade plan**

1. Enumerate `SubscriptDeclSyntax` members in `collectPropertyRequirements`.

2. Derive a synthetic vtable slot name by mangling the subscript's first argument label,
   e.g. `subscript_key` for `subscript(key: K)`.

3. For a `get`-only subscript, generate:

   ```swift
   // vtable slot
   let subscript_key: (UnsafeRawPointer, K) -> V
   // Borrowed struct forwarding subscript
   subscript(key: K) -> V { _vtable.subscript_key(_ptr, key) }
   // withBorrowedWitness vtable init
   subscript_key: { ptr, k in
       UnsafePointer<Self>(OpaquePointer(ptr)).pointee[key: k]
   }
   ```

4. For `get set` subscripts, apply the same two-slot strategy as §9.

5. Emit a note per included subscript (consistent with function-requirement notes).

---

### 3. `init` requirements — silently skipped

**Current behaviour**

`InitializerDeclSyntax` is never visited; protocol `init` requirements generate no vtable
slot and no diagnostic.

**Impact on library protocols**

Neither current library protocol declares `init` requirements.

**Upgrade plan**

`init` requirements are fundamentally incompatible with the vtable pattern: the vtable is
built from an existing instance pointer, but an `init` requirement creates a new instance.
Forwarding it would require capturing a metatype factory closure, not an instance pointer.

Recommended approach: emit an **error** diagnostic when an `init` requirement is
encountered, explaining that initializer requirements are out of scope for `@BorrowedWitness`.
This converts a silent skip into a clear compiler message.

```text
@BorrowedWitness: 'init(...)' is an initializer requirement and cannot be represented
in the vtable — remove @BorrowedWitness or remove the initializer requirement.
```

Full factory-closure support is possible in a future revision but is not planned here.

---

### 4. Static/class requirements — silently broken

**Current behaviour**

`static var foo: T { get }` is a `VariableDeclSyntax`, so it is collected alongside
instance properties. The generated vtable entry:

```swift
foo: { UnsafePointer<Self>(OpaquePointer($0)).pointee.foo }
```

attempts to access a static property via an instance pointer. This is not a Swift instance
member, so it produces a compile error at the call site. The macro silently generates
broken code.

**Upgrade plan**

Short-term (safe):

1. In `collectPropertyRequirements`, inspect `varDecl.modifiers` for a `.static` or
   `.class` keyword token.
2. Emit the same skip note used for generic functions:
   `"@BorrowedWitness: 'foo' is static — excluded from vtable"`.
3. Do not include the property in `requirements`.

Long-term (full support):

Static requirements could be captured in a parallel `StaticPropertyRequirement` list with
vtable slots of type `() -> ReturnType`. The init closure would be:

```swift
foo: { type(of: self).foo }
```

This is captured once in `withBorrowedWitness` before the raw pointer is taken. Implement
as a separate `StaticVTable` companion struct or as additional fields in the existing
`VTable`, depending on whether static and instance requirements need to be separable.

---

### 5. Protocol inheritance — inherited requirements not collected

**Current behaviour**

The macro scans only `proto.memberBlock.members`. For `protocol Q: P`, requirements
declared in `P` are invisible. `BorrowedQ`'s vtable and struct contain only `Q`'s own
requirements.

**Impact on library protocols**

`InductiveKeyPathElement: Sendable, Hashable, Equatable` — all three are system protocols
with no custom witness-table requirements that users would forward through `@BorrowedWitness`.
No immediate impact on library protocols, but user-defined protocol hierarchies are affected.

**Upgrade plan**

SwiftSyntax macros do not have access to the type checker and cannot resolve an inherited
protocol name to its declaration. Two approaches:

**Option A — Diagnostic guidance (recommended for now)**

Inspect `proto.inheritanceClause`. For each inherited type that is not a known system
protocol (e.g., not `Sendable`, `Hashable`, `Equatable`, `Comparable`, `Codable`,
`CustomStringConvertible`, `AnyObject`), emit a note:

```text
@BorrowedWitness: 'Q' inherits from 'P' — requirements from 'P' are not included
in the vtable; apply @BorrowedWitness to 'P' separately or redeclare requirements
in 'Q'.
```

**Option B — Re-declaration pattern**

Document that the user should redeclare inherited requirements they want in the vtable.
This is already common practice in Swift existential workarounds.

Full resolution via a Swift compiler plugin (`CompilerPlugin` + `BuildToolPlugin`) that
has type information is architecturally different and not planned for this macro.

---

### 6. `associatedtype` constraints — silently dropped

**Current behaviour**

```swift
collectAssociatedTypes(from:) -> [String]
```

extracts only `.name.text`. For:

```swift
associatedtype Root: Hashable & Sendable
```

the generated parameter list is `<Root>` — unconstrained. Code that later uses the
vtable or `BorrowedP` has no compile-time guarantee that `Root` is `Hashable`, even if
the protocol requires it.

**Upgrade plan**

1. Replace the return type with a richer struct:

   ```swift
   struct AssociatedTypeInfo {
       let name: String
       let constraints: String?  // e.g., "Hashable & Sendable"
       let defaultType: String?  // see §7
   }
   ```

2. In `collectAssociatedTypes`, also read
   `assocDecl.inheritanceClause?.inheritedTypes.map(\.type.trimmedDescription)`
   and join with ` & `.

3. Thread `AssociatedTypeInfo` through all code-generation helpers and emit constrained
   generic parameter lists:

   ```swift
   struct PVTable<Root: Hashable & Sendable, Value> { ... }
   struct BorrowedP<Root: Hashable & Sendable, Value>: ~Copyable, ~Escapable { ... }
   ```

4. The `withBorrowedWitness` extension's generic params also pick up the constraints,
   making the extension well-formed when the vtable type requires them.

---

### 7. `associatedtype` default types — silently dropped

**Current behaviour**

```swift
associatedtype Value = Int
```

The `= Int` initializer is not read. Generated generic params have no defaults.

**Impact on library protocols**

Neither current library protocol uses associated type defaults.

**Upgrade plan**

1. In `collectAssociatedTypes`, also read
   `assocDecl.initializer?.value.trimmedDescription` and store in `AssociatedTypeInfo.defaultType`.

2. Emit generic parameters with defaults (SE-0393, Swift 5.9+):

   ```swift
   struct PVTable<Value = Int> { ... }
   struct BorrowedP<Value = Int>: ~Copyable, ~Escapable { ... }
   ```

3. Defaults should be emitted only for structs/extensions that allow default generic
   parameters. Verify the Swift version requirement and emit a diagnostic if targeting
   an earlier language mode.

---

### 8. Protocol-level `where` clause — silently dropped

**Current behaviour**

```swift
protocol P where Self: Sendable { ... }
```

`proto.genericWhereClause` is never read. The generated `VTable` and `BorrowedP` structs
do not carry the constraint.

**Upgrade plan**

1. Read `proto.genericWhereClause?.trimmedDescription` (the full `where ...` text).

2. Re-emit it on the generated structs:

   ```swift
   struct PVTable<...> where Self: Sendable { ... }
   ```

   Note: `where Self: ...` requirements are not meaningful on a concrete struct (there is
   no `Self` in a struct context). These must be translated into constraints on the generic
   parameters instead:

   - `where Self: Sendable` → add `Sendable` to each associated type that flows into
     conformance, or drop if the struct's generic params are already constrained.
   - Non-`Self` requirements (e.g., `where Root == Value`) → emit as-is on the struct.

3. The `withBorrowedWitness` extension body naturally inherits the protocol's where clause
   through the conformance context; no separate propagation is needed there.

4. Emit a note for any `Self`-based where requirement that cannot be directly translated to
   a struct-level constraint, and list the untranslatable requirements.

---

### 9. Mutable (`get set`) property requirements — setter not represented

**Current behaviour**

All `VariableDeclSyntax` requirements generate a single `(UnsafeRawPointer) -> T` vtable
slot, regardless of whether the accessor block contains `set`. The setter is silently lost.
`BorrowedP` properties are computed read-only; mutating the original value through the
borrowed witness is impossible.

**Upgrade plan**

Short-term (safe):

1. Detect `{ get set }` by inspecting `binding.accessorBlock?.accessors` for a `set`
   accessor.
2. Emit a note:
   `"@BorrowedWitness: 'foo' has a setter — only the getter is represented in the vtable"`.

Long-term (mutable borrowed witness):

Representing a setter requires:

- A second vtable slot: `(UnsafeMutableRawPointer, T) -> Void`
- `BorrowedP` holding an `UnsafeMutableRawPointer` (instead of `UnsafeRawPointer`) when
  any mutable requirement is present.
- `withBorrowedWitness` using `withUnsafeMutablePointer(to:)` instead of
  `withUnsafePointer(to:)` for mutable call sites.

Cleanest design: generate two distinct witness types when both get-only and get-set
requirements coexist —  `BorrowedP` (immutable, current) and `MutableBorrowedP`
(mutable) — with separate `withBorrowedWitness` and `withMutableBorrowedWitness` entry
points. This is a non-trivial expansion and should be a dedicated plan phase.

---

### 10. `throws`/`async` property or function effects — silently dropped

**Current behaviour**

Swift allows (or is converging toward) `async`/`throwing` property and function
requirements. If present, effects in the type annotation would be silently discarded and
the generated vtable entry would have the wrong type.

**Upgrade plan**

1. Detect effects on `FunctionDeclSyntax` (via `effectSpecifiers.throwsSpecifier`,
   `effectSpecifiers.asyncSpecifier`) and on `VariableDeclSyntax` accessor blocks.

2. For `throws` functions: the vtable slot must use `(UnsafeRawPointer, ...) throws -> T`.
   Swift closures support `throws`. The forwarding method in `BorrowedP` must also be
   marked `throws`. The vtable init closure must propagate `throws`.

3. For `async` functions: the vtable slot must use `async (UnsafeRawPointer, ...) -> T`.
   `withBorrowedWitness` itself would need to become `async` if any requirement is async,
   which changes the signature significantly.

4. `async throws` combinations are supported in Swift 5.5+ closures.

5. Practical recommendation: implement `throws` support as part of the non-generic
   function requirement work (§1). Flag `async` requirements with an error diagnostic
   — `withBorrowedWitness` is synchronous by design and adding `async` to it would
   change the API contract.

---

## Implementation order

> **Plan 2.10 complete:** all items 0a–11 below are implemented except `async`
> (deferred by design). The table is preserved for historical reference.

| Priority | Feature | Gate | Status |
|---|---|---|---|
| 0a | §0.1–§0.2 — add `~Escapable` to `BorrowedP` | Package.swift approval | **Done (Plan 2.10 Phase 1)** |
| 0b | §0.3 — `MutableBorrowedP` + `withMutableBorrowedWitness` | After §0a; SE-0519 (Swift 6.4) | **Done (Plan 2.10 Phase 1)** |
| 1 | §4 — static var diagnostic | None | **Done (Plan 2.10 Phase 1)** |
| 2 | §3 — init diagnostic | None | **Done (Plan 2.10 Phase 1)** |
| 3 | §6 — associatedtype constraints | None | **Done (Plan 2.10 Phase 1)** |
| 4 | §7 — associatedtype defaults | None | **Done (Plan 2.10 Phase 1)** |
| 5 | §8 — protocol `where` clause | None | **Done (Plan 2.10 Phase 1)** |
| 6 | §5 — inheritance diagnostic | None | **Done (Plan 2.10 Phase 1)** |
| 7 | §1 — non-generic function requirements | §0a | **Done (Plan 2.10 Phase 1)** |
| 8 | §10 — `throws` on functions | §0a + §1 | **Done (Plan 2.10 Phase 1)** |
| — | §10 — `async` on functions | — | **Deferred by design** — error diagnostic emitted |
| 9 | §9 — mutable property note | None | **Done (Plan 2.10 Phase 1)** |
| 10 | §9 — full mutable borrowed witness | §0b | **Done (Plan 2.10 Phase 1)** |
| 11 | §2 — subscript requirements | §0a | **Done (Plan 2.10 Phase 1)** |
