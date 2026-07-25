# Inductive Types in Swift — Theory Map & Literature Review

**Date:** 2026-07-24
**Status:** Living research note (companion to `2026-07-24-gadt-macro-design.md`).
**Purpose:** Capture, against context rot, the type-theory landscape behind turning `@GADT` into a
general inductive-type system in Swift, plus a literature review pressure-testing the encoding choices.

> The design decisions distilled from this note live in §14 of the design doc. This note is the
> *why* and the *sources*; the design doc is the *what*.

---

## Part A — Theory map (synthesis)

### A.1 Are GADTs the standard tool, or is there something better?

- GADTs are the standard **practical** tool at Swift's type-system tier — the tool Haskell and OCaml
  reach for, for type-indexed data (well-typed interpreters, type-safe ASTs).
- They are **not** the top of the hierarchy. In dependently typed languages (Agda, Idris, Lean,
  Coq) the standard tool is **inductive families**, which subsume GADTs and are strictly more
  expressive: indices can be **values**, not just types (`Vec A n` — a vector statically known to
  have length `n`). GADTs are essentially the "types-only" shadow of inductive families.
- Inductive families require dependent types Swift does not have. So we are using the right tool for
  our tier, but the *organizing theory* — not the GADT feature per se — is what should steer a
  general macro.

### A.2 The organizing lens: initial algebras of polynomial functors

An inductive type **is the initial algebra of a functor `F`**:

- Constructors bundle into a single map `F X → X` (an **F-algebra**).
- The type is the **least fixpoint** `μF`.
- `fold` / the visitor **is** the unique **catamorphism** `cata : (F X → X) → μF → X`.

Consequences:

1. The design's `fold`/`Visitor` is on canonical footing — fold-as-eliminator, visitor-as-F-algebra.
2. The **general shape of "any inductive type"** is already known: a **polynomial functor** /
   **container** (Abbott–Altenkirch–Ghani) — a set of constructor *shapes* plus, per shape, a family
   of *recursive positions*. Every strictly-positive inductive type is the initial algebra of one;
   the universal instance is the **W-type**. Our macro is, mathematically, "generate the initial
   algebra of the polynomial functor these cases describe."
3. It exposes the **dual we currently omit**: the **final coalgebra `νF`** with **`unfold`
   (anamorphism)** — coinduction.

### A.3 Gaps ranked by relevance to the project's stated direction (linear/affine types → effects, session types)

1. **Coinduction (`νF` + unfold).** Streams, infinite processes, **session-type continuations**,
   **effect handlers** are coinductive. Current design is purely inductive → will wall out exactly
   where it is aimed.
2. **Linearity (`~Copyable`).** Session types are *linear coinductive* structures (consume a channel
   exactly once, step by step). Constructors + eliminator should not architecturally exclude a
   move-only carrier.
3. **Recursion schemes beyond `cata`.** Paramorphism (fold + original sub-term), hylo (fold∘unfold),
   apo, histo/futu. Bare catamorphism can't see the original substructure. Ref: Meijer/Fokkinga/
   Paterson, *"Bananas, Lenses, Envelopes and Barbed Wire"* (1991).
4. **Type-equality witnesses (`:~:` / `Refl`).** The sound replacement for the `as!` casts
   `WhenToUseAGADT.md` indicts — recover a type equality with a runtime witness instead of a force
   cast. Cf. Haskell `Data.Type.Equality`.
5. **Strict positivity.** A legitimate inductive type may never place the recursive type left of an
   arrow (`data Bad = Bad (Bad -> Bad)` is not inductive; it breaks totality/consistency). Swift
   won't enforce it; the macro should at least document, ideally diagnose.

### A.4 A serious alternative encoding: tagless-final

Instead of "a data type + an interpreter that folds it," represent the AST as **overloaded
constructors in a protocol**, with each interpreter a **conformance** (Carette–Kiselyov–Shan,
*"Finally Tagless, Partially Evaluated"*).

- Swift protocols with associated types make tagless-final unusually idiomatic — arguably *more*
  idiomatic than the initial/GADT encoding.
- It sidesteps the "can a macro emit a protocol / does `any` cost heap" issues — there is no stored
  data type; the value *is* its interpretation.
- **Expression problem trade:** initial/GADT makes adding **operations** (folds) cheap and
  **constructors** expensive; tagless-final flips it. **"Data types à la carte"** (Swierstra, 2008)
  recovers both in the initial style via functor coproducts (`:+:`, `:<:`).
- Our `Induction`-protocol-witness design is already halfway to tagless-final — worth a deliberate
  choice rather than drift.

### A.5 Encoding menu (for reference)

| Encoding | Idea | Strength | Weakness |
|---|---|---|---|
| Sum-of-products (Swift `enum`) | tagged union | native, readable | type refinement lost under erasure |
| **Initial / GADT** (this design) | per-constructor witnesses + fold | easy to add operations | hard to add constructors; needs the induction protocol |
| **Church / Böhm–Berarducci** | value *is* its fold (`∀r. (r→r)→r→r`) | heap-light, no stored ADT | O(n) re-inspection; awkward predecessor/pattern re-match |
| **Scott** | value *is* its one-step case analysis | O(1) pattern match | folds need explicit recursion |
| **Tagless-final** | constructors as protocol reqs | extensible constructors; no data type | adding operations harder (mitigable) |
| **PHOAS** | binders via meta-language functions | clean variable binding | requires parametricity discipline |

### A.6 Swift-reality caveats

- **No higher-kinded types** — can't abstract over `F<_>` directly; fake it with associated types
  (awkward). Main friction vs. Haskell for making `F` first-class.
- **No dependent types** — no value indices (`Vec n`); GADT-tier indexing is the ceiling.
- **No totality / termination / productivity checker** — folds fine; coinduction relies on
  programmer-guaranteed productivity.

Net framing: a **library-level embedding of (co)algebras of polynomial functors, with macro sugar** —
a respectable target, not a type theory.

---

## Part B — Deep-research brief (questions passed to the research harness)

Primary question: *For a library-level "inductive type system" in a language with protocols/generics
but no higher-kinded or dependent types (Swift), what are the state-of-the-art encodings of inductive
and coinductive data, and which best support type-indexed ASTs, effect systems, and linear session
types?*

Sub-questions:

1. **Containers / polynomial functors in practice** — is the container view used in real libraries,
   or is it purely semantic? Any codegen precedents (generate `map`/`cata`/`ana` from a functor spec)?
2. **Tagless-final vs. GADT/initial for effect systems** — current consensus for extensible effect
   handlers and DSLs; where each wins; hybrid approaches.
3. **Coinduction without dependent types** — encoding `νF`/streams/session continuations in
   Haskell/Scala/Rust/Swift-like languages; productivity in the absence of a checker.
4. **Linear session types encodings** — how session types are embedded in general-purpose languages
   (Rust `session-types`, Haskell, Scala); the role of move-only / linear resources.
5. **Recursion-schemes libraries** (Haskell `recursion-schemes`, Scala Matryoshka/Droste, others) —
   which schemes are actually used; codegen ergonomics.
6. **GADT encodings in languages without native GADTs** (Swift, Go, Kotlin, TypeScript) — visitor,
   final-tagless, Church/Scott; measured trade-offs.
7. **Type-equality witnesses** (`:~:`) idioms and their ergonomics as an `as!` replacement.

---

## Part C — Deep-research report

*Produced by the `deep-research` harness, 2026-07-24 (run `wf_d87b1265-09b`). 108 agents · 26 sources
fetched · 124 claims extracted · 25 adversarially verified (3-vote) · 24 confirmed / 1 killed · 10
findings after synthesis. Sources are uniformly peer-reviewed (TCS/JFP/Fundamenta Informaticae) or
originating-author primary pages; no blog-quality source survived verification.*

### C.0 Executive summary

State of the art for a library-level inductive/coinductive type system in a host **without HKT or
dependent types** rests on **two complementary, formally-grounded pillars**:

1. **Initial / algebraic side — containers (polynomial functors)** (Abbott–Altenkirch–Ghani): a
   proven **normal form for *all* strictly positive types**, both inductive (`μ`, via W-types) and
   coinductive (`ν`, via M-types), with a full-and-faithful representation theorem making container
   morphisms *exactly* the natural transformations. **Indexed containers** extend this to strictly
   positive *families* (type-indexed ASTs) without extending the core theory. From a functor/container
   spec one derives `map`/`cata`/`ana`/`hylo` — and even **zippers via the derivative (one-hole
   contexts)** — uniformly.
2. **Final / tagless side — tagless-final** (Carette–Kiselyov–Shan): encodes typed terms as
   *combinator functions* rather than data constructors, ruling out ill-typed and open terms with
   **no GADTs, no dependent types, no tag-elimination pass**, giving total, tag-error-free
   interpreters and solving the expression problem on both axes.

The two representations are provably related by a **total, interpretation-preserving bijection**
(coinciding with Böhm–Berarducci in the first-order case). Swierstra's **Data types à la carte** +
the **Freer monad** supply the modular free-monad foundation for extensible effect systems.

**Bottom line for this macro:** the container-spec→`cata`/`ana` codegen *and* the tagless-final DSL
encoding are **achievable in Swift today**. What is **fundamentally blocked** is the *generic*
fixpoint abstraction (`Mu f` / `Nu f a`), the coproduct `:+:`/`:<:`, Freer's higher-kinded `m`, and
dependent indexing — all need HKT/dependent types. The macro must **monomorphize these per datatype**
(struct-per-case + datatype-specific `cata`/`ana`), not express them once generically. **This
directly validates the core design choice** (§3 decisions 3 & 5 of the design doc).

### C.1 Confirmed findings

| # | Finding (confidence) | Sources |
|---|---|---|
| 1 | **Containers are a normal form for all strictly positive types.** `F X = Σ(s:S).(P s → X)`; container morphisms are full-and-faithfully the natural transformations (Representation Theorem 3.4). All types from `0,1,+,×,Σ,→,μ,ν` (left-of-arrow closed) are containers (Cor. 6.1). *(high)* | cont-tcs.pdf; jpartial.pdf |
| 2 | **Container class is closed under `μ` (initial algebras, W-types) AND `ν` (terminal coalgebras, M-types):** `⟦μF⟧ ≅ μ⟦F⟧`, `⟦νF⟧ ≅ ν⟦F⟧`. One functor spec encodes **both** inductive and coinductive datatypes. *(high)* | cont-tcs.pdf; Gibbons OPLSS'22 |
| 3 | **Indexed containers** are the normal form for strictly positive *families*, without extending the core theory; closed under parameterized initial algebras **and** terminal coalgebras (final reduced to initial via indexed M-from-W). Underpins type-indexed ASTs / well-typed interpreters. *(high — but dependent indexing is the Swift-blocked frontier)* | jcont.pdf (JFP 2015) |
| 4 | **From a non-recursive shape functor, derive the recursive type + schemes uniformly:** `μf = In(f (μf))`; `cata φ (In x) = φ (bimap id (cata φ) x)`; dually `νf a = Out(f a (νf a))`, `ana` by reversing arrows (admits streams / session continuations). **Swift caveat: `Mu f`/`Nu f a` need HKT → macro must monomorphize per datatype and generate specialized `cata`/`ana`.** *(high)* | Gibbons OPLSS'22 |
| 5 | **The derivative of a datatype = its type of one-hole contexts (Huet's zipper), generically for all polynomial functors**, satisfying product/chain rules and (co)algebra laws. Differentiating a `μ` yields another `μ` (path to a hole is always finite). → generic **zipper/navigation codegen** for the macro's datatypes. *(high)* | jpartial.pdf ("d for Data") |
| 6 | **Tagless-final** encodes typed terms as combinator functions (type classes / protocols) — the coalgebraic structure of λ-calculus — ruling out ill-typed AND open terms with **no GADTs, no dependent types, no tag-elimination**; interpreter is total and cannot produce a tag error. **The leading GADT-free route to well-typed interpreters, idiomatic in Swift today via protocols.** *(high)* | CKS JFP; okmij tagless-final |
| 7 | **Tagless-final solves the expression problem on both axes** (new forms *and* new interpretations); one term → many folds (eval, compile, staged, partial-eval, CPS). Known weakness: awkward for **non-fold** ops (pattern-match, transform, equality). *(high)* | CKS JFP; okmij |
| 8 | **Final (tagless) and initial (algebraic/GADT) representations are formally equivalent** — a total bijection preserving interpretations (= Böhm–Berarducci in the first-order case). The macro may offer/choose either, knowing they interconvert (higher-order initial side needs GADTs). *(high)* | okmij tagless-final |
| 9 | **Data types à la carte** (Swierstra, JFP 2008): modular assembly via functor coproduct `:+:` + subtyping `:<:`, and the *same* technique **combines free monads** → recognized foundation of modular effect systems. **Swift caveat: `:+:`/`:<:` lean on HKT → monomorphize.** *(high)* | DTalC (JFP 2008) |
| 10 | **Freer monad (FFree)** needs **no `Functor` constraint** on the effect signature — Monad/Functor/Applicative arise by construction — lowering the type-class/HKT burden for effect rows. Still presupposes a higher-kinded `m` Swift can't abstract generically. *(high)* | Kiselyov & Ishii, Haskell Symp. 2015 |

### C.2 Refuted / killed (do not rely on)

- **"`generic-functor` derives Functor/Foldable/Bitraversable from GHC.Generics"** — verdict **1-2
  refuted**. Do **not** cite as precedent for spec→instance codegen; the surviving codegen evidence
  is *theoretical* (Gibbons), not library-demonstrated. Source: hackage `generic-functor`.

### C.3 Caveats (verbatim-critical for this project)

1. **HKT / dependent-type blockers — the central practical concern.** Every *generic* fixpoint here
   (`μf = In(f (Mu f))`, `νf a`, DTalC's `:+:`/`:<:`, Freer's higher-kinded `m`, once-and-for-all
   `cata`/`ana` over "any Bifunctor") presupposes **HKT Swift lacks** → achievable **only by
   monomorphization inside the macro** (struct-per-case fixpoint + datatype-specific
   `cata`/`ana`/derivative per enum), *not* as reusable generic library types. Dependent indexing
   (indexed containers, Σ/Π/W/M) is *more deeply* blocked — type-indexed ASTs must be simulated via
   phantom-typed protocol witnesses or tagless-final, not true indexed containers. **Tagless-final
   is the one technique fully idiomatic in Swift today** (protocols = type classes).
2. **Coverage gaps — under-evidenced by this run (be honest about these):**
   - **Linear/affine session types & `~Copyable`/move-only analogues (target c — the stated end
     goal): ZERO surviving high-confidence claims.** Effectively unanswered here; needs a dedicated
     follow-up.
   - **Recursion-schemes *libraries*** (Haskell `recursion-schemes`, Scala Matryoshka/Droste;
     para/apo/histo/hylo codegen ergonomics): represented only by Gibbons' pedagogical definitions,
     no library-usage evidence.
   - **GADT encodings in Swift/Kotlin/TS/Go with *measured* trade-offs** (heap, dispatch): no
     surviving claims — only the abstract initial↔final bijection touches this.
   - **Propositional type-equality witnesses (`:~:`/`Refl`) as an `as!` replacement:** no surviving
     claim (the `Data.Type.Equality` source was fetched but its claims didn't reach the verified top-25).
3. Source quality uniformly high; results foundational (2004–2015) and stable (a 2024 Cubical-Agda
   formalization only strengthens the container fixpoint results). Two findings are 2-1 splits
   (container restatement; "central result" framing of the derivative paper) but corroborated by 3-0
   claims.

### C.4 Open questions → follow-up research (carried forward)

1. **Linear/affine session types (target c):** concrete state-of-the-art encodings in Rust
   (`session-types` crate, move-only channels), Haskell (`LinearTypes`), Scala, OCaml; how
   `~Copyable` (affine) and `~Escapable` (region-scoped) map onto session continuations. *No verified
   claims — dedicated follow-up needed.*
2. **Measured GADT-encoding trade-offs** in GADT-less languages (visitor vs tagless-final vs
   Church/Böhm–Berarducci vs Scott): which is cheapest for a Swift struct-per-case macro (heap,
   dispatch, ergonomics)?
3. **Type-equality witnesses:** can a Swift phantom-typed equality witness principledly replace
   `as!`/`unsafeCoerce` in the lifting macro, and at what ergonomic/runtime cost?
4. **Recursion schemes beyond `cata`/`ana`** (para/apo/hylo/histo/futu) actually used in production,
   and their per-datatype monomorphized codegen shape (no HKT to host a generic `Fix`).

### C.5 Cross-check against the design doc's §14 axes

| §14 axis / extension | Literature verdict |
|---|---|
| Framing: macro = initial algebra `μF` of a polynomial functor | **Confirmed & sharpened.** Containers are the *proven normal form*; the framing is exactly right. |
| Struct-per-case + per-type generated scaffolding (vs. a generic `Fix`) | **Strongly validated.** Generic `Mu f`/`cata` need HKT Swift lacks → per-datatype monomorphization is *the* correct route, not a compromise. |
| Coinduction (`νF` + unfold) as roadmap extension | **Reinforced.** Same container framework yields `ν` from the *same* cases-spec — the macro could generate the coinductive dual (unfold) alongside the inductive fold. |
| Encoding choice (initial/GADT vs tagless-final) | **Sharpened.** Tagless-final is fully idiomatic in Swift *today* and provably interconvertible with the initial encoding; the `Induction`-witness design is already near-tagless-final. Consider offering both. |
| Strict positivity guardrail | **Reinforced.** The container normal form *is* the strictly-positive fragment — strict positivity is the right boundary to document/diagnose. |
| Type-equality witnesses (`:~:`) | **Under-evidenced** — carried to follow-up C.4(3); design axis stands but unsupported by this run. |
| Linearity (`~Copyable`) — roadmap-critical | **Not covered (gap).** Zero claims; the single most important follow-up (C.4(1)) for the session-types goal. |
| **New opportunity surfaced:** datatype **derivative = zipper / one-hole context** | Generic navigation codegen for the macro's types (relevant to optics traversal); not previously in §14 — worth recording as a future capability. |

**No literature finding contradicts the current design.** The two additions worth making: (a) record
the **derivative/zipper** capability as a future codegen opportunity, and (b) elevate **linear
session types** (C.4(1)) to the top of the follow-up research queue, since this run left it unanswered.

### C.6 Source list

**Primary (peer-reviewed / originating authors):**

- Abbott, Altenkirch, Ghani — *Containers: Constructing Strictly Positive Types* (TCS 2005) — https://people.cs.nott.ac.uk/psztxa/publ/cont-tcs.pdf
- Altenkirch, Ghani, Hancock, McBride, Morris — *Indexed Containers* (JFP 2015) — https://people.cs.nott.ac.uk/psztxa/publ/jcont.pdf
- Abbott, Altenkirch, Ghani, McBride — *∂ for Data (Differentiating Data Structures)* (Fund. Inf. 2005) — https://people.cs.nott.ac.uk/psztxa/publ/jpartial.pdf
- Gibbons — OPLSS 2022 lecture notes (recursion schemes / fixpoints) — https://www.cs.uoregon.edu/research/summerschool/summer22/lectures/Gibbons2notes.pdf
- Carette, Kiselyov, Shan — *Finally Tagless, Partially Evaluated* (JFP) — https://homes.luddy.indiana.edu/ccshan/tagless/jfp.pdf
- Kiselyov — Tagless-final page (initial↔final bijection, Böhm–Berarducci) — https://okmij.org/ftp/tagless-final/index.html and .../course/Boehm-Berarducci.html
- Swierstra — *Data Types à la Carte* (JFP 2008) — https://www.cambridge.org/core/journals/journal-of-functional-programming/article/data-types-a-la-carte/14416CB20C4637164EA9F77097909409
- Kiselyov & Ishii — *Freer Monads, More Extensible Effects* (Haskell Symp. 2015) — https://okmij.org/ftp/Haskell/extensible/more.pdf
- *Codata in Action* — https://www.microsoft.com/en-us/research/uploads/prod/2020/01/CoDataInAction.pdf
- Geuvers — *Church-Scott representation of inductive and coinductive data* — http://www.cs.ru.nl/~herman/PUBS/ChurchScottDataTypes.pdf
- `Data.Type.Equality` (base docs) — https://hackage.haskell.org/package/base/docs/Data-Type-Equality.html
- `recursion-schemes` TH (makeBaseFunctor) — https://hackage.haskell.org/package/recursion-schemes-5.2.2.2/docs/Data-Functor-Foldable-TH.html

**Secondary / practitioner (context only):** simonjf.com session-type implementations; Ferrite (Rust session types) book; peddie.github.io encodings; serokell tagless-final intro; HaskellWiki Catamorphisms.

**Refuted source:** hackage `generic-functor` (claim killed 1-2).
