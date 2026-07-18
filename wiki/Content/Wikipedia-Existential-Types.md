---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
url: https://en.wikipedia.org/wiki/Existential_type
---

# Wikipedia: Existential type

**URL requested:** [Existential type](https://en.wikipedia.org/wiki/Existential_type)  
**Actual content:** **redirect** → [Type system § Existential types](https://en.wikipedia.org/wiki/Type_system#Existential_types)  
**Also:** polymorphism type table on the same page (∀ vs ∃)  
**License:** Wikipedia text available under CC BY-SA (ingest is a summary, not a verbatim dump)

Canonical **type-theory** framing of existentials as ∃-quantified types, modules/ADTs, and the Mitchell–Plotkin slogan. Theory landing: [[TypeTheory/Existential-Types]]. Swift surface: [[TypeTheory/Opaque-Types]].

## What the article contributes

| Claim | Detail |
|---|---|
| Notation | Existential type <math>\exists\alpha.\tau</math> vs universal <math>\forall\alpha.\tau</math> |
| Intro rule (informal) | If <math>M:\exists\alpha.\tau</math>, then the underlying type is <math>\tau[\alpha:=\sigma]</math> for **some** (unknown) <math>\sigma</math> |
| Dual | Universal: works for **any** <math>\sigma</math> (parametric polymorphism) |
| Classic use | Record types as **module / ADT interfaces** — hide representation type `X` |
| Example interface | <math>T = \exists X.\{a:X;\ f:(X\to\mathrm{int})\}</math> |
| Implementations | `{a:int; f:int→int}` and `{a:float; f:float→int}` both inhabit `T` |
| Client safety | Given `t:T`, `t.f(t.a)` is well-typed **without knowing** `X` |
| Inference | Checking which existential a module has is hard → often need **as** annotations |
| History | Mitchell & Plotkin 1988: *“Abstract types have existential type”* (TOPLAS 10:3) — primary PDF [[Content/Mitchell-Plotkin-Abstract-Types-Existential-1988]] |
| Calculus | Second-order λ-calculus akin to System F, but with ∃ instead of (or in addition to) ∀ |

## Worked module sketch (from the article)

```text
T = ∃X { a: X; f: (X → int) }

intT   = { a: int;   f: (int → int) }   as T
floatT = { a: float; f: (float → int) } as T

// for any t : T
t.f(t.a)  // OK — same abstract X in both components
```

Clients of `T` are isolated from whether `X` is `int` or `float`.

## Map onto this wiki’s Swift stack

| Theory (Wikipedia) | Swift / IKP |
|---|---|
| <math>\exists \alpha.\tau</math> | [[Content/SE-0335-Existential-Any]] `any P` — “there exists a type…” |
| Pack module as existential | Type-erase concrete value into box |
| Unpack / use abstract `X` | Member access; [[Content/SE-0352-Implicit-Open-Existentials]] open into generics |
| Universal <math>\forall</math> | Generics / `some` parameters — caller or static choice of type |
| Opaque single witness | [[TypeTheory/Opaque-Types]] `some P` (identity preserved; not full ∃ packaging of *varying* types) |
| ADT = existential type | [[GADT]] / `.branch` payload `any InductiveKeyPathElement<…>` hides concrete tail shape |
| Annotation `as ∃…` | Explicit `as any P`; constrained existentials (future SE-0353+) |

## nLab companion

[[Content/nLab-Existential-Type]] — requested nLab *existential type* URL is **404**; nLab routes the constructive story through *dependent sum type* (Σ) and *existential quantifier* (‖Σ‖). Use both sources to avoid equating PL `any` packages with HoTT Σ-pairs.

## Related pages

[[TypeTheory/Existential-Types]] · [[Content/Mitchell-Plotkin-Abstract-Types-Existential-1988]] · [[Content/nLab-Existential-Type]] · [[TypeTheory/Opaque-Types]] · [[Content/SE-0309-Unlock-Existentials]] · [[Content/SE-0335-Existential-Any]] · [[Content/SE-0352-Implicit-Open-Existentials]] · [[GADT]] · [[DependentTypes]]
