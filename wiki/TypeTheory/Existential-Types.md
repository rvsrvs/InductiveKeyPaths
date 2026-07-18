---
type: knowledge
domain: tech
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
---

# Existential Types (theory)

A value of an **existential type** packages a **hidden witness type** together with a term that uses that type. Clients know that *some* type exists satisfying the interface; they do not know *which*.

**Sources:**

- Foundational paper: [[Content/Mitchell-Plotkin-Abstract-Types-Existential-1988]] (TOPLAS 1988 PDF)
- TAPL-style tutorial slides: [[Content/Debusmann-Existential-Types-Slides]] (Saarland WS 2002)
- Programming / ADT survey: [[Content/Wikipedia-Existential-Types]]
- nLab: page *existential type* is **missing** (404); constructive treatment is *dependent sum type* + *existential quantifier* — [[Content/nLab-Existential-Type]]

Swift’s practical spelling is `any` — see [[TypeTheory/Opaque-Types]] and SE-0309 / 0335 / 0346 / 0352 / 0353. **Language history (ObjC → PAT wall → modern stack):** [[TypeTheory/Swift-Existential-Evolution]].

## Notation and dual of polymorphism

| Kind | Form | Reading |
|---|---|---|
| **Universal** (parametric polymorphism) | <math>\forall\alpha.\tau</math> | Works for **any** choice of <math>\alpha</math> |
| **Existential** | <math>\exists\alpha.\tau</math> | Works for **some** (unknown) choice of <math>\alpha</math> |

Informally: if <math>M:\exists\alpha.\tau</math>, then there is a concrete <math>\sigma</math> such that the “unpacked” contents have type <math>\tau[\alpha:=\sigma]</math>. The client of `M` cannot pick <math>\sigma</math>; the **implementation** did when it packed the value.

Contrast Swift:

| Theory | Swift-ish |
|---|---|
| ∀ — generic function | `func f<T: P>(_ x: T)` / `some P` in parameter position |
| ∃ — existential package | `any P` (boxed protocol type) |
| Single static unknown | `some P` return (opaque; one type, identity preserved) |

> Opaque `some` is **not** the same as classical module-style ∃: `some` fixes one type for the compiler; `any` allows the witness to **change** and erases identity. Both hide a name from the *client*, for different reasons.

## Modules and abstract data types

Existentials are the type-theoretic account of **abstract data types** and **modules**: a record whose fields share a private representation type.

```text
T = ∃X. { a: X; f: X → Int }

// two different packs into the same interface
intImpl   : T   // X = Int
floatImpl : T   // X = Float

// client, knowing only T:
use(t: T) = t.f(t.a)   // well-typed for any pack
```

Properties:

- **Same abstract `X`** appears in multiple components → operations that need the representation stay coherent inside the package.
- Clients of `T` are insulated from the choice of `X`.
- Inferring the intended ∃ type of a concrete record is often **impossible** without an annotation (“pack as `T`”).

### Mitchell–Plotkin (1988) — full source note

[[People/John-C-Mitchell]] & [[People/Gordon-Plotkin]], *Abstract Types Have Existential Type*, ACM TOPLAS 10(3):470–502, July 1988 (POPL 1985). PDF: [[Content/Mitchell-Plotkin-Abstract-Types-Existential-1988]].

**Data algebra:** private carrier + operations, access limited to declared ops (Ada package / CLU cluster / ML `abstype`).

**SOL language:** System F–style calculus with:

```text
pack τ M₁ … Mₙ to ∃t.σ     -- intro: hide representation τ
abstype t with x:σ is M in N  -- elim: open package in scope N
```

Typing: implementations `Mᵢ` must have types `[τ/t]σᵢ`. The existential annotation is **required in the syntax** so pack has a unique type. Reduction:

```text
abstype t with x:σ is (pack τ M to ∃t.σ) in N  →  [M/x][τ/t]N
```

**Scope rules (AB.2 / AB.3):** free names in the body must not smuggle the abstract type from outer scopes; the abstract type must not appear free in the body’s result type (representation does not escape). These are the 1980s formal cousins of “don’t leak the box’s concrete type.”

**Formulas-as-types:** ∃ intro/elim match intuitionistic proof rules for existential quantifiers; ∀ matches polymorphic types (Girard / Reynolds).

This is the slogan behind “the path tail is some unknown concrete path type that implements `InductiveKeyPathElement`.”

## Pack and open (operations)

| Operation | Meaning | Swift analogue |
|---|---|---|
| **Pack** / intro (`pack τ … to ∃t.σ`) | Hide concrete representation as ∃ | Forming a value of `any P` / `any P<Args>` |
| **Open** / elim (`abstype … is M in N`) | Name the witness for a **scope** | Member access on `any P`; [[Content/SE-0352-Implicit-Open-Existentials]] at generic calls |
| **Type annotation on pack** | Unique existential interface | Explicit `any` + SE-0353 constraints; `as any P` |
| **Type erasure of results** | After open, re-hide as ∃ / upper bound | SE-0352 result erasure to `any …` |

Opening does not magically make two separately packed values share a witness: each pack chooses its own representation. That is why `==` on two `any Equatable` values fails without a shared open.

### TAPL rules (Debusmann slides)

[[Content/Debusmann-Existential-Types-Slides]] present the Pierce TAPL formulation (same as Mitchell–Plotkin in spirit):

```text
Γ ⊢ t : [S/X]T
──────────────────────────────── T-PACK
Γ ⊢ ⟨S, t⟩ as ∃X.T : ∃X.T

Γ ⊢ t1 : ∃X.T1
Γ, X, x:T1 ⊢ t2 : T2
X ∉ FV(T2)
──────────────────────────────── T-UNPACK
Γ ⊢ open ⟨X, x⟩ = t1 in t2 : T2

open ⟨X,x⟩ = (⟨S,t⟩ as _) in t2  →  [S/X][t/x]t2
```

**Encoding via universals** (duality `∃ ≝ ¬∀¬`):

```text
∃X.T  ≝  ∀Y. (∀X. T → Y) → Y
```

Pack supplies `S` and `t` to a continuation; open applies the package to the result type and a λ over the abstract type. Clients stay **parametric in X** → representation independence (same open results for observationally equivalent packs).

### ADT vs object packaging

| | ADT style | Object style |
|---|---|---|
| What is abstract | Shared type; values are bare rep elements | Each value is a full `∃X.{state, methods}` package |
| Mix different reps | No (one module / one abstract type) | Yes — freely intermix |
| Binary methods | Yes (shared rep) | No in pure form (cannot open second arg’s rep) |
| Mutators | Update shared abstract values | Must **repack** after changing state |

IKP’s boxed path tail is **object-style** (each tail its own package). Prefix algebra / same-type ops that need a shared concrete `Tail` push toward **ADT / Plan 6 generics**.

## Relation to other type formers

| Former | Relation to ∃ |
|---|---|
| Universal ∀ | Dual quantifier; generics / System F |
| Dependent sum Σ | Constructive pair `(x, y:B(x))` — **stronger** than logic ∃ or PL erasure (see below) |
| Recursive types μ | Orthogonal (structure may recurse; representation still packable as ∃) |
| Coproducts + | Dynamic choice of **constructor**; ∃ is dynamic choice of **type** |

## nLab angle: Σ, logic ∃, and PL existentials (three notions)

[[Content/nLab-Existential-Type]] records that nLab has **no** page titled *existential type*. Its type-theoretic story goes through:

### Dependent sum (Σ)

```text
Γ ⊢ A type    Γ, x:A ⊢ B(x) type
─────────────────────────────────
Γ ⊢ Σ_{x:A} B(x) type
```

A term is a **pair** `(x, y)` with `y : B(x)`. nLab also calls this **dependent coproduct** / dependent pair type; it is adjoint dual to **dependent product** Π. Special cases: non-dependent `B` → product `A × B`; `A = Bool` → binary sum.

### Logic ∃ as truncation of Σ

On nLab *existential quantifier*, under propositions-as-types:

```text
∃ x:A. P(x)  ≃  ‖ Σ_{x:A} P(x) ‖
```

Propositional truncation / bracket type **forgets which witness** was chosen — you only retain that *some* `x` existed. Elimination is the left-rule style: to prove `Q` from ∃, assume a generic `x` and `P(x)` (and `Q` must not depend on which `x`).

### Programming-language “existential types”

The Wikipedia / Mitchell–Plotkin story (modules, ADTs, pack/open of a **type** variable) is **not** a separate nLab page. Operationally it sits nearer:

- packing a value so the **type** of the representation is erased (Swift `any`, System-F-style ∃ packages), than
- open Σ (where the first component remains a first-class term).

| | Keeps witness term? | Keeps type identity? |
|---|---|---|
| Σ pair | Yes | Yes (for that term) |
| Logic ‖Σ‖ | No (only proposition) | n/a |
| PL / Swift `any` | Value yes, **type** no | Erased — may change at runtime |

SE-0352 “opening” is a limited **elim** of the PL package into a generic context — not full Σ projection of a static type.

## Relevance to InductiveKeyPath

```swift
case branch(
    keyPath: KeyPath<Root, Next>,
    child: any InductiveKeyPathElement<Next, Value>
)
```

| Theory concept | IKP |
|---|---|
| Pack concrete path as ∃ | Store heterogeneous tails under one existential interface |
| Hidden witness type | Child’s internal intermediate types erased |
| Client uses only interface | `keyPath`, algebra via protocol requirements / open into generics |
| ADT slogan | The inductive path *as a value* is an abstract type with existential packaging of the recursive case |
| Why Plan 6 | Prefer a **universally** quantified / monomorphic generic `Tail` parameter (no runtime pack) for Embedded — concrete ∀-style specialization instead of ∃ box |

Stack:

1. Theory — this page / Wikipedia  
2. Syntax — [[Content/SE-0335-Existential-Any]]  
3. PAT unlock — [[Content/SE-0309-Unlock-Existentials]]  
4. Open into generics — [[Content/SE-0352-Implicit-Open-Existentials]]  
5. Pedagogy — [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]]  
6. Cost & GADT — [[GADT]]

---

## HoTT / MLTT Σ (Rijke)

In [[Content/Rijke-Introduction-to-HoTT-2019]], the **dependent pair type** `∑(x:A) B(x)` is an ordinary inductive type with visible `pr₁` / `pr₂` — the **open** Σ of the nLab, not a hidden PL package. Identity types of Σ-types are characterized as Σ of identity types (Rijke §7.3). That is the constructive default; classical “existential type” as information-hiding is the Mitchell–Plotkin / Swift `any` story above. Overview: [[TypeTheory/Homotopy-Type-Theory]].

## Related pages

[[Content/Mitchell-Plotkin-Abstract-Types-Existential-1988]] · [[Content/Debusmann-Existential-Types-Slides]] · [[People/John-C-Mitchell]] · [[People/Gordon-Plotkin]] · [[Content/Wikipedia-Existential-Types]] · [[Content/nLab-Existential-Type]] · [[TypeTheory/Opaque-Types]] · [[GADT]] · [[KeyPathElement]] · [[InductiveKeyPath]] · [[DependentTypes]] · [[TypeTheory/ProductCoproduct]] · [[TypeTheory/Homotopy-Type-Theory]] · [[TypeTheory/Identity-Types]] · [[Content/Rijke-Introduction-to-HoTT-2019]] · [[Content/SE-0309-Unlock-Existentials]] · [[Content/SE-0335-Existential-Any]] · [[Content/SE-0352-Implicit-Open-Existentials]] · [[Content/SE-0353-Constrained-Existentials]]
