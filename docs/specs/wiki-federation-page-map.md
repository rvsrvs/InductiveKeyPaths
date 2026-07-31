# Wiki Federation — Per-Page Routing Map

> **Plan:** `2026-07-30-wiki-federation-split-design` Phase 1
> **Source vault:** `$ROOT/wiki` (`rvsrvs/InductiveKeyPaths.wiki.git`)
> **Generated:** 2026-07-31
> **Scope:** Authoritative **nested** pages under the seven namespaces only.
> Root-level `Namespace-….md` files are **generated GitHub slug aliases**
> (`sync-github-wiki-slugs.sh`) and are **not** separate map rows — they follow
> their nested source's destination at publish time.
> Accidental in-wiki copies under `wiki/.claude/` and `wiki/.grok/` are
> **out of scope** for federation (not vault content); remove or ignore at
> migrate time.

## Locked reserved prefixes

`TypeTheory` · `Tooling` · `Brain` · `IKP`

These are **registered wiki names**, never real content folder roots in a
member vault's address space for cross-wiki links.

## `wiki-forest.json` schema (locked)

```json
{
  "<WikiName>": {
    "url": "https://github.com/<owner>/<Repo>/wiki",
    "slugStyle": "hyphen"
  }
}
```

| Field | Type | Meaning |
|---|---|---|
| key | string | Registered wiki name (`Brain`, `TypeTheory`, `Tooling`, `IKP`) |
| `url` | string | Canonical GitHub wiki base URL |
| `slugStyle` | string | Always `hyphen` for this forest |

Example (owner `rvsrvs`, OQ1 IKP repo slug confirmed plural):

```json
{
  "Brain":      { "url": "https://github.com/rvsrvs/Brain/wiki",             "slugStyle": "hyphen" },
  "TypeTheory": { "url": "https://github.com/rvsrvs/TypeTheory/wiki",        "slugStyle": "hyphen" },
  "Tooling":    { "url": "https://github.com/rvsrvs/Tooling/wiki",           "slugStyle": "hyphen" },
  "IKP":        { "url": "https://github.com/rvsrvs/InductiveKeyPaths/wiki", "slugStyle": "hyphen" }
}
```

## Routing rules applied

| Current namespace | Destination rule |
|---|---|
| `TypeTheory/` | → TypeTheory |
| `Tooling/` | → Tooling |
| `People/` | → Brain |
| `Optics/` | → TypeTheory unless title/path is IKP design/impl → IKP |
| `Content/`, `Reference/`, `Learning/` | split by concern (tooling keywords → Tooling; IKP keywords → IKP; else → TypeTheory) |

Ambiguous auto-routes that may need human eyes are marked `⚠ review`.

## Page map

| Page | Current namespace | Destination | Rationale | Review? |
|---|---|---|---|---|
| `Content/Abrahams-GADT-Reformulation-2024.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Boisseau-Gibbons-Yoneda-Profunctor-Optics-2018.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/CMU-Linear-Types-Lecture.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Carette-Kiselyov-Shan-Finally-Tagless-2009.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/DEV-Noncopyable-Safer-Swift-2025.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/DeLine-Fahndrich-Adoption-Focus-2002.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Debusmann-Existential-Types-Slides.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Generics-Manifesto-Associated-Type-Inference.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Generics-Manifesto-Major-Extensions.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Generics-Manifesto-Maybe.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Generics-Manifesto-Minor-Extensions.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Generics-Manifesto-Parameterized-Declarations.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Generics-Manifesto-Removing-Restrictions.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Generics-Manifesto-Syntactic-Improvements.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Generics-Manifesto-Unlikely.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Gregor-Swift-For-Cpp-Move-Semantics.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Groff-Improving-UI-of-Generics-2019.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Hacking-With-Swift-Noncopyable-5.9.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Hacking-With-Swift-Noncopyable-6.0.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Hopkins-Stop-Paying-for-Free-Monads.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Huang-et-al-Skill-Self-Play-2026.md` | Content | **Tooling** | Technique / agentic tooling / skill literature | ⚠ review |
| `Content/Inami-Functional-iOS-Architecture-2020.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Infinum-Non-Copyable-Types.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Infinum-Swift-Ownership.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Jano-Copyable-Types.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Khattab-et-al-DSPy-2023.md` | Content | **Tooling** | Technique / agentic tooling / skill literature | ⚠ review |
| `Content/Kiselyov-Typed-Tagless-Final-Interpreters-2012.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/LearnSwift-Ownership.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Mitchell-Plotkin-Abstract-Types-Existential-1988.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/NilCoalescing-Noncopyable-Types.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Ownership-Manifesto.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Ownership-Performance-Roadmap-2021.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Parameter-Packs-Future-Directions.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Penner-Optics-By-Example-2020.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Pickering-Gibbons-Wu-Profunctor-Optics.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Pillmore-Roman-Profunctor-Optics-Categorical-View-2020.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/PointFree-Swift-Prelude-Optics.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Reddit-Borrowing-Consuming-2024.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Rijke-Introduction-to-HoTT-2019.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Riley-Categories-of-Optics-2018.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Rocca-ADTs-Swift-2018.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Rocca-Lenses-Prisms-Swift-2017.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Rocca-Swift-Profunctor-HKT-Gist-2018.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Rocca-Why-Monads-2018.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/SE-0157-Recursive-Protocol-Constraints.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/SE-0233-AdditiveArithmetic.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/SE-0244-Opaque-Result-Types.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/SE-0280-Enum-Cases-as-Protocol-Witnesses.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/SE-0283-Tuples-Equatable-Comparable-Hashable.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/SE-0309-Unlock-Existentials.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/SE-0335-Existential-Any.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/SE-0346-Primary-Associated-Types.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/SE-0352-Implicit-Open-Existentials.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/SE-0353-Constrained-Existentials.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/SE-0366-Consume-Operator.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/SE-0371-Isolated-Synchronous-Deinit.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/SE-0377-Borrowing-Consuming.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/SE-0390-Noncopyable-Structs-Enums.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/SE-0393-Parameter-Packs.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/SE-0398-Variadic-Generic-Types.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/SE-0399-Tuple-of-Value-Pack-Expansion.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/SE-0408-Pack-Iteration.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/SE-0415-Function-Body-Macros.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/SE-0427-Noncopyable-Generics.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/SE-0429-Partial-Consumption.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/SE-0432-Noncopyable-Switch.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/SE-0437-Noncopyable-Stdlib-Primitives.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/SE-0446-Nonescapable-Types.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/StackOverflow-Function-Called-Only-Once.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Swift-Forums-Copyable-Completion-Handlers-2024.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Swift-Forums-Escaping-Consuming-Functions-2024.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Swift-Forums-Featherweight-Swift-2020.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Swift-Forums-GADTs-2020.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Swift-Forums-Linear-Types-2021.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Swift-Forums-Must-Consume-Type-2025.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Swift-Forums-Once-Callable-Closure-2024.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Swift-Forums-Ownership-Docs-Gap-2025.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Swift-Forums-Parametrized-Deinit-2023.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Swift-Forums-Safe-Async-Continuations-2026.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Swift-Forums-What-Is-Copyable-For-2026.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Swift-Generics-Manifesto.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/SwiftWithVincent-Noncopyable.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/TSPL-Opaque-and-Boxed-Protocol-Types.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Thomson-Introduction-to-Recursion-Schemes-2014.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Thomson-Recursion-Schemes-Part-2-2015.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Thomson-Recursion-Schemes-Part-3-2016.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Thomson-Recursion-Schemes-Part-4-2017.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Van-Laarhoven-CPS-Lenses-2009.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/WWDC22-Design-Protocol-Interfaces.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/WWDC22-Embrace-Swift-Generics.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/WWDC24-Consume-Noncopyable-Types.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Wadler-Linear-Types.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Wei-GADT-Swift-Gist-2017.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Wikipedia-Existential-Types.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/Wikipedia-Substructural-Type-System.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/_index.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Content/nLab-Existential-Type.md` | Content | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Learning/Kmett-Lenses-Talk.md` | Learning | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Learning/Linear-Types-Research-Queue.md` | Learning | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Learning/Optics-By-Example.md` | Learning | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Learning/_index.md` | Learning | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Optics/AffineTraversal.md` | Optics | **TypeTheory** | General optics theory under Optics/ |  |
| `Optics/CaseKeyPath.md` | Optics | **TypeTheory** | General optics theory under Optics/ |  |
| `Optics/Composition.md` | Optics | **TypeTheory** | General optics theory under Optics/ |  |
| `Optics/Fold.md` | Optics | **TypeTheory** | General optics theory under Optics/ |  |
| `Optics/GADTImplementationNotes.md` | Optics | **IKP** | Optics page is IKP design/impl-specific | ⚠ review |
| `Optics/InductiveCasePath.md` | Optics | **TypeTheory** | General optics theory under Optics/ |  |
| `Optics/InductiveKeyPath.md` | Optics | **IKP** | Optics page is IKP design/impl-specific | ⚠ review |
| `Optics/Initial-vs-Final-Optics.md` | Optics | **TypeTheory** | General optics theory under Optics/ |  |
| `Optics/Iso.md` | Optics | **TypeTheory** | General optics theory under Optics/ |  |
| `Optics/KeyPathElement.md` | Optics | **TypeTheory** | General optics theory under Optics/ |  |
| `Optics/Lens.md` | Optics | **TypeTheory** | General optics theory under Optics/ |  |
| `Optics/LensLaws.md` | Optics | **TypeTheory** | General optics theory under Optics/ |  |
| `Optics/MacroSystem.md` | Optics | **TypeTheory** | General optics theory under Optics/ |  |
| `Optics/Observer-Pattern.md` | Optics | **TypeTheory** | General optics theory under Optics/ |  |
| `Optics/OpticAlgebra.md` | Optics | **TypeTheory** | General optics theory under Optics/ |  |
| `Optics/Polymorphic-Optics.md` | Optics | **TypeTheory** | General optics theory under Optics/ |  |
| `Optics/Prism.md` | Optics | **TypeTheory** | General optics theory under Optics/ |  |
| `Optics/PrismLaws.md` | Optics | **TypeTheory** | General optics theory under Optics/ |  |
| `Optics/Profunctor-Optics.md` | Optics | **TypeTheory** | General optics theory under Optics/ |  |
| `Optics/Profunctor-vs-InductiveKeyPath.md` | Optics | **IKP** | Optics page is IKP design/impl-specific | ⚠ review |
| `Optics/Swift-Profunctor-Implementations.md` | Optics | **TypeTheory** | General optics theory under Optics/ |  |
| `Optics/Traversal.md` | Optics | **TypeTheory** | General optics theory under Optics/ |  |
| `Optics/Van-Laarhoven.md` | Optics | **TypeTheory** | General optics theory under Optics/ |  |
| `Optics/What-Are-Optics.md` | Optics | **TypeTheory** | General optics theory under Optics/ |  |
| `Optics/_index.md` | Optics | **TypeTheory** | General optics theory under Optics/ |  |
| `People/Abhilasha-Lodha.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/ArchiveExplorer.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Bartosz-Milewski.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Brandon-Williams.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Chris-Penner.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Dan-Zheng.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Daniel-Pearson.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Dave-Abrahams.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Delba-de-Oliveira.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Doug-Gregor.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Edward-Kmett.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Egbert-Rijke.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Elviro-Rocca.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Emily-Pillmore.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Gordon-Plotkin.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Guillaume-Boisseau.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Holly-Borla.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Jeremy-Gibbons.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Joe-Groff.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/John-C-Mitchell.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Jordan-Rose.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Mario-Roman.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Matthew-Johnson.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Matthew-Pickering.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Max-Desiatov.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Mitchell-Riley.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Nicolas-Wu.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Omar-Khattab.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Patrick-Thomson.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Richard-Wei.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Siyuan-Huang.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Slava-Pestov.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Stephen-Celis.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/Yasuhiro-Inami.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `People/_index.md` | People | **Brain** | Cross-cutting people pages live on the hub |  |
| `Reference/Access-Log.md` | Reference | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Reference/Claude-Code-Tooling-Repos.md` | Reference | **Tooling** | Technique / agentic tooling / skill literature | ⚠ review |
| `Reference/Schema.md` | Reference | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Reference/_index.md` | Reference | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Reference/bow-optics.md` | Reference | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Reference/pointfree-swift-prelude-optics.md` | Reference | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Reference/swift-case-paths.md` | Reference | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Reference/typelift-focus.md` | Reference | **TypeTheory** | Theory / language / type-system literature (default broader topic) |  |
| `Tooling/Agent-Loop-Pattern.md` | Tooling | **Tooling** | Namespace is technique / kit knowledge companion |  |
| `Tooling/Claude-Code-Harness-Files.md` | Tooling | **Tooling** | Namespace is technique / kit knowledge companion |  |
| `Tooling/Claude-Code-Harness-Loop.md` | Tooling | **Tooling** | Namespace is technique / kit knowledge companion |  |
| `Tooling/Claude-Code-Verification-Loops.md` | Tooling | **Tooling** | Namespace is technique / kit knowledge companion |  |
| `Tooling/Context-Engineering-Claude-5.md` | Tooling | **Tooling** | Namespace is technique / kit knowledge companion |  |
| `Tooling/DSPy.md` | Tooling | **Tooling** | Namespace is technique / kit knowledge companion |  |
| `Tooling/LangGraph-Workflow-Pathways.md` | Tooling | **Tooling** | Namespace is technique / kit knowledge companion |  |
| `Tooling/Less-Context-Better-Agents.md` | Tooling | **Tooling** | Namespace is technique / kit knowledge companion |  |
| `Tooling/Skill-Self-Play.md` | Tooling | **Tooling** | Namespace is technique / kit knowledge companion |  |
| `Tooling/_index.md` | Tooling | **Tooling** | Namespace is technique / kit knowledge companion |  |
| `TypeTheory/CategoryTheory.md` | TypeTheory | **TypeTheory** | Namespace is subject theory |  |
| `TypeTheory/Contractible-Types.md` | TypeTheory | **TypeTheory** | Namespace is subject theory |  |
| `TypeTheory/DependentTypes.md` | TypeTheory | **TypeTheory** | Namespace is subject theory |  |
| `TypeTheory/Existential-Types.md` | TypeTheory | **TypeTheory** | Namespace is subject theory |  |
| `TypeTheory/GADT.md` | TypeTheory | **TypeTheory** | Namespace is subject theory |  |
| `TypeTheory/Higher-Kinded-Types.md` | TypeTheory | **TypeTheory** | Namespace is subject theory |  |
| `TypeTheory/HistoryOfProtocols.md` | TypeTheory | **TypeTheory** | Namespace is subject theory |  |
| `TypeTheory/Homotopy-Type-Theory.md` | TypeTheory | **TypeTheory** | Namespace is subject theory |  |
| `TypeTheory/Identity-Types.md` | TypeTheory | **TypeTheory** | Namespace is subject theory |  |
| `TypeTheory/Initial-vs-Final-Encodings.md` | TypeTheory | **TypeTheory** | Namespace is subject theory |  |
| `TypeTheory/Linear-Types.md` | TypeTheory | **TypeTheory** | Namespace is subject theory |  |
| `TypeTheory/Monad.md` | TypeTheory | **TypeTheory** | Namespace is subject theory |  |
| `TypeTheory/Monoid.md` | TypeTheory | **TypeTheory** | Namespace is subject theory |  |
| `TypeTheory/Opaque-Types.md` | TypeTheory | **TypeTheory** | Namespace is subject theory |  |
| `TypeTheory/Parameter-Packs.md` | TypeTheory | **TypeTheory** | Namespace is subject theory |  |
| `TypeTheory/ProductCoproduct.md` | TypeTheory | **TypeTheory** | Namespace is subject theory |  |
| `TypeTheory/Recursion-Schemes.md` | TypeTheory | **TypeTheory** | Namespace is subject theory |  |
| `TypeTheory/Swift-Existential-Evolution.md` | TypeTheory | **TypeTheory** | Namespace is subject theory |  |
| `TypeTheory/WhenToUseAGADT.md` | TypeTheory | **TypeTheory** | Namespace is subject theory |  |
| `TypeTheory/_index.md` | TypeTheory | **TypeTheory** | Namespace is subject theory |  |

## Summary counts

| Destination | Count |
|---|---|
| TypeTheory | 148 |
| Tooling | 13 |
| Brain | 35 |
| IKP | 3 |
| **Total nested rows** | **199** |

## Verification

Phase 1 "Verified by" — vault nested page set must equal map page paths (one destination each).
Extract only table rows whose path ends in `.md`:

```bash
ROOT=$(git rev-parse --show-toplevel)
find "$ROOT/wiki"/{Content,Learning,Optics,People,Reference,Tooling,TypeTheory} -name '*.md' \
  | sed "s|^$ROOT/wiki/||" | sort > /tmp/vault-pages.txt
rg '^\| `[^`]+` \|' "$ROOT/docs/specs/wiki-federation-page-map.md" \
  | sed -E 's/^\| `([^`]+)`.*/\1/' | rg '\.md$' | sort -u > /tmp/map-pages.txt
diff -u /tmp/vault-pages.txt /tmp/map-pages.txt
```

## Notes

- **OQ1:** IKP registry URL uses `InductiveKeyPaths` (plural) matching the wiki origin.
- **OQ2:** Only `People/` is treated as Brain-cross-cutting for this map; no other namespace
  bulk-routed to Brain.
- Generated root slug aliases and in-wiki `.claude`/`.grok` trees are excluded from rows above.
