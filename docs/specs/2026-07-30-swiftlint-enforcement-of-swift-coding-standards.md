# Design — SwiftLint Enforcement of Swift Coding Standards

> **Status:** P1 YAML subset **landed** (plan `2026-07-30-swiftlint-yaml-low-hanging-fruit-enforcement`); P2–P4 deferred
> **Date:** 2026-07-30
> **Author:** investigation session (`wt/claude`)
> **Release kind:** patch tooling — additive lint rules; no library API change
> **Source of standards:** `.claude/skills/coding-standards/references/swift/**`
> **Companion constraints:** `Evolution.md`, root `.swiftlint.yml`, `Tests/.swiftlint.yml`
> **SwiftLint version surveyed:** 0.65.0 (Homebrew)

---

## 1. Problem

Most Swift coding standards in this repository are enforced by **human judgment**
(`coding-standards` skill, code-review, phase-review). A smaller set is already
enforced mechanically via regex `custom_rules` and a few built-in SwiftLint
metrics. That leaves a large gap: agents and humans can violate hard rules and
still pass `swift build` / a lightly configured `swiftlint`.

The goal of this investigation is to decide, **rule by rule**, which standards can
become rigorous SwiftLint enforcement — and via which mechanism — so a later plan
can land the highest-value subset without false-positive thrash.

### What “SwiftLint plugin” means here

The phrase collides two distinct mechanisms. This document treats them separately:

| Mechanism | What it is | Fit for this repo |
|---|---|---|
| **A. SPM / Xcode build-tool plugin** | Runs stock `swiftlint` during build (`SwiftLintBuildToolPlugin` / `SwiftLintPlugins`) | Delivery path only — does not add project-specific rules |
| **B. Regex `custom_rules`** | YAML patterns in `.swiftlint.yml` | Already used; good for token bans; weak on AST shape |
| **C. Native Swift custom rules** | Compiled `SwiftSyntaxRule` / analyzer rules (same style as upstream rules) | Best fit for structural standards; historically needs a **custom SwiftLint build** (Bazel / forked binary), not Homebrew alone |
| **D. Built-in / opt-in rules** | Configure severity, thresholds, path filters | Free wins; several map partially to our standards |

When this doc says **“feasible as a SwiftLint rule”**, it means B, C, or D can
detect the violation with acceptable false-positive rates. When it says
**“plugin delivery”**, it means mechanism A (or a package-local plugin that wraps
a custom binary from C).

---

## 2. Goals

1. Inventory every **Swift** standard under `coding-standards/references/swift/`
   and classify enforcement feasibility.
2. Prefer **rigorous** detection (AST / SwiftSyntax) over fragile regex when the
   standard is structural.
3. Identify **quick wins** (enable or retune stock rules; extend regex bans)
   vs **investment** (native custom rule package).
4. Explicitly mark standards that **must stay review-only** (judgment, process,
   architecture, test strategy).
5. Respect project gates: zero warnings as errors, no unapproved `Package.swift`
   dependency changes, worktree discipline.

## 3. Non-goals

- Implementing rules in this investigation (design only).
- Enforcing **non-Swift** hierarchies (`bash/`, `workflow/`, `context/`,
  `governance/`) — those belong in shell guards / skill review, not SwiftLint.
- Replacing MacroTesting / snapshot tests for generated-code formatting.
- Guaranteeing Embedded-runtime correctness beyond syntactic bans (the compiler
  and Embedded target builds remain authoritative for “does this compile under
  Embedded?”).

---

## 4. Current enforcement baseline

Root `.swiftlint.yml` already encodes a partial subset:

| Existing rule / config | Standard it approximates |
|---|---|
| `embedded_swift_no_any` (regex) | No bare `Any` type (partial) |
| `no_combine_import` (regex) | Prefer structured concurrency |
| `no_any_keypath_array` (regex) | Evolution / Plan 2.2 |
| `no_nonisolated_unsafe` (regex, warning) | CLAUDE hard constraint |
| `no_unchecked_sendable` (regex, warning) | CLAUDE hard constraint |
| `no_weak_self_closure` (regex) | No `[weak self]` |
| `no_deinit` (regex) | Prefer `~Copyable` / consume |
| `file_length`, `type_body_length`, `cyclomatic_complexity`, `nesting` | Size metrics (looser than §2.1 method length) |
| opt-in: `empty_count`, `empty_string`, `fatal_error_message`, `redundant_nil_coalescing`, `force_unwrapping` | General hygiene |

Notable **gaps** relative to written standards:

- `function_body_length` is **disabled** while §2.1 mandates **20 executable
  lines** (and counts differently from SwiftLint’s line count).
- Most Embedded prohibitions (`any P`, `@escaping`, untyped `throws`,
  `DispatchQueue`, `Mirror`, `@objc`, …) are **not** linted.
- Code-organization rules (no-parameter → property, no top-level functions, no
  static builders) are **not** linted.
- UI standards and testing standards are almost entirely review-only.

---

## 5. Feasibility rubric

| Grade | Meaning | Typical vehicle |
|---|---|---|
| **F1 — Stock config** | Built-in or opt-in rule covers (or nearly covers) the standard after threshold / path config | YAML only |
| **F2 — Regex custom rule** | Token or simple pattern ban; low ambiguity; match_kinds filters work | `custom_rules` |
| **F3 — Native SwiftSyntax rule** | Needs AST visitors, parent/sibling context, or precise syntax kinds | Custom compiled rule |
| **F4 — Analyzer / type-aware** | Needs type-checked AST or whole-module facts | `swiftlint analyze` or compiler plugin |
| **F5 — Not SwiftLint** | Process, judgment, architecture, external tools, or false positives dominate | Review, tests, scripts, compiler |

A standard is **recommended for automation** only at F1–F3 with a clear
false-positive story. F4 is feasible but expensive (clean compiler log,
slower CI). F5 should not be forced into SwiftLint.

**Path / target scoping** is assumed for almost every rule:

- Production `Sources/**` vs `Tests/**` (already partially split).
- Macro implementation targets (e.g. `OpticsMacros`, `*Syntax`) may be
  **exempt** from Embedded bans but **subject** to macro organization rules.
- Macro-**generated** expansion is not seen as normal Sources text; formatting
  / inlining rules for generated code are primarily enforced by MacroTesting
  snapshots, not SwiftLint on Sources.

---

## 6. Inventory by hierarchy

Citations use the coding-standards paths under
`.claude/skills/coding-standards/references/swift/`.

### 6.1 `swift/core/` — always-on production Swift

#### 6.1.1 `01-QuickReference.md` — prohibited / allowed constructs

This file is a summary of rules detailed elsewhere. Feasibility is evaluated on
the underlying constructs:

| Construct / ban | Grade | Notes |
|---|---|---|
| `Any`, `AnyObject` | **F2→F3** | Regex exists for `Any` but misses many shapes; F3 on `AnyTypeSyntax` / `AnyObject` identifiers is rigorous |
| `@escaping` | **F2 / F3** | Attribute token ban is F2; F3 can exempt non-production targets cleanly |
| Untyped `throws` | **F3** | Distinguish `throws` vs `throws(E)`; regex false-positives on comments/docs are avoidable with syntax |
| Runtime class instantiation | **F4 / F5** | Distinguishing “allowed static singleton class” from “heap graph of classes” needs type + design judgment |
| `Mirror`, `type(of:)` | **F2** | Stable call-site tokens |
| `@objc`, `NSObject` | **F2 / F1** | Regex or stock patterns; `legacy_objc_type` helps for Foundation bridges |
| `@dynamicMemberLookup` / `@dynamicCallable` | **F2** | Attribute names |
| `any Protocol` existentials | **F3** | Prefer SwiftSyntax `some`/`any` type syntax; regex on `\bany\s+` is noisy |
| `DispatchQueue` / GCD | **F2** | Identifier ban + import `Dispatch` |
| `NSString`, `NSArray`, … | **F1** | Enable / tighten `legacy_objc_type` |
| `[Error]` / existential collections | **F3** | Array of existential / `Error` type syntax |
| Untyped pointers (`UnsafeRawPointer` misuse) | **F5 / partial F2** | Documented exceptions; ban-all is too blunt |
| `.tab` in macro trivia | **F2** | On macro/syntax targets: `\.tab\b` |
| Static builder functions | **F3** | See macros §4.4.7 / core §2.4 |
| Allowed patterns (`async`, actors, Atomics, KeyPath, …) | **F5** | Preferences, not bans — do not lint “must use X” |

#### 6.1.2 `02-CodeOrganization.md`

| Standard | Grade | Recommendation |
|---|---|---|
| **§2.1 Method length ≤ 20 executable lines** | **F3** (partial F1) | Coarse net **landed** via plan `2026-08-12-bash-and-swift-size-limit-enforcement`: stock `function_body_length` warning 20 / error 25. Stock still counts all body lines, not executable-only; the precise F3 `SwiftProjectRules` executable-line rule remains future work. Treat initializers and computed properties consistently. |
| **§2.3 No-parameter functions → computed properties** | **F3** | High value. Visitor: `FunctionDeclSyntax` with empty parameter clause, not an operator, not a protocol requirement that must stay a method, not `@main`, not `static func main`, careful with `async`/`throws` (properties can be `async throws` in modern Swift — policy must state allowed shapes). Correctable is possible but risky; start as error without autocorrect. |
| **§2.4 Top-level functions prohibited** | **F3** | Detect `FunctionDeclSyntax` at file/code-item root. Exempt `@main`, test helpers if any live outside suites (prefer none), and operator declarations if top-level. Strong fit for native rule. |
| Recursive decomposition guidance | **F5** | Pedagogical; length rule is the mechanical proxy. |

#### 6.1.3 `03-TypeSafety.md`

| Standard | Grade | Recommendation |
|---|---|---|
| Prefer generics / opaque types over erasure | **F5** | Style preference; existential bans are the mechanical edge |
| Interface-over-examples (public API self-guiding) | **F5** | Doc/API design judgment |

#### 6.1.4 `04-MemoryManagement.md`

| Standard | Grade | Recommendation |
|---|---|---|
| Types larger than a pointer default to `~Copyable` | **F5** | Needs layout size + product judgment; not a linter |
| Parameters marked `borrowing` / `consuming` / `inout` | **F3 / F4** | F3 can flag **unannotated** parameters on non-trivial types heuristically (noisy). True enforcement needs type size / copyability → F4 or leave to review. Start as **opt-in warning** on selected targets if attempted. |
| Prefer `async` until sync is required | **F5** | Default preference, not a mechanical ban on sync |
| Typed throws or `Result` | **F3** | Same as untyped-`throws` ban; `Result` alternative is allowed so the rule is “no bare `throws`”, not “must use Result” |

#### 6.1.5 `05-ErrorHandling.md`

| Standard | Grade | Recommendation |
|---|---|---|
| Typed throws only | **F3** | Core automation candidate |
| `Result` for recoverable errors | **F5** | Allowed, not mandatory |
| `reportIssue` for programmer errors | **F5 / partial F2** | Can ban `assertionFailure` misuse only with policy; choosing `reportIssue` vs `preconditionFailure` is contextual |
| No `reportIssue` for expected failures | **F5** | Semantic |

#### 6.1.6 `06-SyntaxTargetOrganization.md`

These standards describe a **CAINS multi-macro package layout** (`CainsSyntax`,
per-macro `*Syntax` targets, no SwiftSyntax extensions in the macro target).
This package’s targets differ (`OpticsMacros`, `InductiveKeyPathSyntax`, …), but
the **shape** of the rules still applies where analogous.

| Standard | Grade | Recommendation |
|---|---|---|
| Separate syntax target per macro | **F5** | Package architecture; enforce in plan/review of `Package.swift` |
| Shared target only for 2+ consumers | **F5** | Needs dependency graph + usage judgment |
| No SwiftSyntax extensions in macro executable target | **F3** | Path-scoped: in macro implementation target(s), flag `extension` whose extended type is under `SwiftSyntax` modules / known syntax type suffixes (`*Syntax`). High value if macro targets grow. |
| File named after extended type (`TypeName.swift` / `TypeName+Feature.swift`) | **F1 / F3** | Stock `file_name` is disabled; can enable with custom `file_name` regex or a native rule comparing primary type/extension to file name. Feature `+` splits need allow-lists. |
| Reuse before create / no duplicate helpers | **F5** | Needs cross-file semantic similarity |

---

### 6.2 `swift/embedded/` — Embedded / WASM compatibility

Applies to production code and **macro-generated** code; **not** to
compile-time macro implementation (per standards). Lint configs must
**exclude** macro implementation targets from these rules (or use a nested
`.swiftlint.yml`).

#### 6.2.1 Type restrictions (`02-TypeRestrictions.md`)

| Standard | Grade | Recommendation |
|---|---|---|
| No `Any` / `AnyObject` | **F2→F3** | Upgrade existing regex to SwiftSyntax |
| No `@escaping` | **F2 / F3** | Production-only |
| No untyped `throws` | **F3** | Same as core error handling |
| No runtime class graphs | **F4 / F5** | Allow static-only classes; hard for lint |

#### 6.2.2 Runtime restrictions (`03-RuntimeRestrictions.md`)

| Standard | Grade | Recommendation |
|---|---|---|
| No `Mirror` / reflective `type(of:)` | **F2** | Quick win |
| No `as?` / `as!` on existential soup | **F5 / partial F3** | Casts are sometimes legitimate; ban-all is wrong |
| No `@objc`, `NSObject`, `#selector`, KVO/KVC, `Unmanaged` | **F2** | Quick win set |
| No `@dynamicMemberLookup` / `@dynamicCallable` | **F2** | Quick win |

#### 6.2.3 Type system restrictions (`04-TypeSystemRestrictions.md`)

| Standard | Grade | Recommendation |
|---|---|---|
| No `any P` (existentials) | **F3** | Highest-value Embedded rule after typed throws |
| No `AnyHashable` / `AnySequence` / `AnyCollection` / `AnyIterator` | **F2** | Identifier bans |
| No `[any …]` / `[Error]` existential arrays | **F3** | |
| No metatype arrays `[Any.Type]`, existential metatypes | **F3** | |
| Prefer structs over class allocation | **F5** | Design |

#### 6.2.4 Advanced restrictions (`05-AdvancedRestrictions.md`)

| Standard | Grade | Recommendation |
|---|---|---|
| Restricted raw/untyped pointer use | **F5** | Allow-list + documentation requirement |
| No `DispatchQueue` / `OperationQueue` / `NSLock` / `Thread` / semaphores | **F2** | Quick win |
| No Foundation ObjC bridges (`NSString`, `NSURL`, …) | **F1** | `legacy_objc_type` |
| No `UserDefaults` / `NotificationCenter` / `Bundle.main` patterns | **F2** | Optional; may be too strict for example targets — path-scope |
| Codable with untyped throws | **F3** | Covered by typed-throws rule |

---

### 6.3 `swift/macros/` — macro implementation & generation standards

| Standard | Grade | Recommendation |
|---|---|---|
| Macro impl exempt from Embedded bans | **Config** | Nested config / path exclude — not a “rule” |
| No primitive string/int macro parameters | **F3** | Inspect `MacroDeclSyntax` parameter types in Definitions targets |
| `names:` must list generated decls | **F5 / compiler** | Already a **compiler** error when missing |
| No string-interpolation code emission | **F3** | Flag `return ["""…"""]` / `DeclSyntax(stringLiteral:)` style emission in expansion methods; allow internal string processing — needs careful AST patterns to avoid false positives |
| No top-level helpers; init / property equivalence (§4.4.*) | **F3** | Overlaps core §2.3–2.4; strengthen in macro/syntax targets |
| Static builder functions prohibited (§4.4.7) | **F3** | Flag `static func` in macro/syntax targets whose return type is SwiftSyntax-related or `[DeclSyntax]`, with allow-list for protocol requirements (`expansion` methods) |
| Extension placement on return type | **F5** | Needs architecture review |
| SwiftSyntax wrapping / pattern guidance (§4.5) | **F5** | Expertise docs; compiler already fails bad wraps |
| No `.tab` trivia; use `.spaces(n)` | **F2** | Easy regex on syntax targets |
| Generated formatting (multi-line generics, trivia) | **F5** | Enforce via **MacroTesting snapshots**, not SwiftLint on generators (generators can still be natively linted for *calling* shared helpers) |
| Trivia parameters on custom inits; no call-site `.with(\.trailingTrivia)` | **F3** | Detect `.with(\.leadingTrivia` / `.with(\.trailingTrivia` outside of designated helper files |
| Inlining: wrappers `@inlinable @inline(__always)`; core `@inlinable` only | **F5 on Sources** | Expansion output → snapshots. Optional F3 on generator call sites that build attributes. |
| Visibility matching `init` | **F5** | Snapshot / review |
| Macro limitations list (§4.6 — no import emission, no `@main`, …) | **F5** | Planning constraint; expansion-time compiler rejection |
| Function parameter formatting helpers (§4.7) | **F5 / tests** | Shared initializers + snapshots |

---

### 6.4 `swift/testing/`

| Standard | Grade | Recommendation |
|---|---|---|
| Swift Testing only (`@Test`, `#expect`) | **F2 / F3** | Ban `import XCTest`, `XCTAssert*`, `func test…` in Tests (with rare bridge allow-list). F3 preferred for `func test` false positives. |
| No `assert` / `precondition` in tests | **F2** | |
| Prefer `@Test(arguments:)` over loops | **F5** | Judgment |
| `@Suite` only when needed | **F5** | |
| `withKnownIssue` vs commented tests | **F5** | |
| Test file length ≤ 400 | **F1** | Nested `Tests/.swiftlint.yml` already raises limits to 500/700 — **tighten** if standard is law |
| Prefer real doubles over mock frameworks | **F5** | |
| Error-path coverage | **F5** | |
| `expectNoDifference` / `expectDifference` over `#expect(==)` | **F3** | Flag `#expect(`…`==`…`)` in Tests; allow non-equality expects. High value, some noise on scalar compares. |
| No re-link transitive test deps | **F5** | `Package.swift` review / script |
| MacroTesting happy/diagnostic coverage checklists | **F5** | Process + review |
| Snapshot determinism / recording protocol | **F5** | `swift-testing-pro` / scripts |
| Warnings-as-errors on tests | **F5** | `Package.swift` / build settings |

---

### 6.5 `swift/ui/` — SwiftUI standards

Most UI rules are **performance/architecture judgment**. A few are mechanical.

| Standard | Grade | Recommendation |
|---|---|---|
| Sections as `View` types, not `private var` body fragments | **F5** | Heuristic length of `body` only as weak proxy |
| Narrow inputs | **F5** | |
| Cheap `init` | **F5** | |
| No single-child `Group` | **F3** | Detect `Group { SingleExpr }` — feasible, watch `if`/`ForEach` exceptions |
| `@State` must be `private` | **F1** | Enable opt-in **`private_swiftui_state`** (built-in; currently off) |
| Prefer `@Observable` over `ObservableObject` | **F2** | Ban new `ObservableObject` / `@Published` in UI paths (migration allow-list) |
| `@Observable` + `@MainActor` | **F4 / F5** | |
| Equatable properties on models | **F5** | |
| Observation granularity / row inputs | **F5** | |
| KeyPath bindings over `Binding(get:set:)` | **F3** | Detect `Binding(get:` / `Binding(get:set:)` in View bodies |
| Prefer `@Entry` | **F5** | Soft preference for new keys |
| Environment: no closures in keys, stable defaults | **F5** | |
| `@Animatable` guidance | **F5** | |
| `ForEach` identity (no `.indices` / `id: \.offset`) | **F2 / F3** | Ban common anti-patterns: `id: \.offset`, `ForEach(0..<` |
| Localization rules | **F5 / partial F2** | Hard in general; optional ban of `Text(verbatim:)` misuse policies |
| Soft-deprecated APIs (e.g. `NavigationView`) | **F2** | Maintain a denylist of soft-deprecated symbols; update with SDK |

**Note:** This package currently has little or no shipping SwiftUI surface. UI
rules are still worth classifying for future targets and for the standards hub
completeness; prioritize only if UI targets appear.

---

### 6.6 `Evolution.md` — migration hard errors

These are “do not use removed APIs.” Compiler failures already catch many; lint
catches **stringly** residues and wrong imports earlier.

| Constraint family | Grade | Recommendation |
|---|---|---|
| Old prism import modules / renamed macros | **F2** | Regex on `import InductiveKeyPathMacros`, etc. (extend existing evolution custom rules) |
| Flat GADT constructor type names | **F2** | Identifier denylist (`InductiveKeyPathLeaf`, …) |
| Removed protocols (`LensTypes`, `PrismTypes`, …) | **F2** | Identifier denylist |
| `@Lens(… names:)` | **F2 / F3** | |
| `@GADT` without `namespace:` | **F5 / compiler** | Macro diagnostic already |
| Copying `.borrowed` families | **F5 / compiler** | Ownership diagnostics |

---

## 7. Cross-cutting recommendation: rule delivery architecture

### 7.1 Do not conflate “plugin” with “custom rules”

1. **Rules package (logic):** implement F3 rules as a small SwiftPM library of
   `SwiftSyntax`-based checks **or** a documented fork/Bazel-built SwiftLint
   binary that embeds them (upstream model for “Swift custom rules”).
2. **Delivery (plugin):** optionally wire `SwiftLintBuildToolPlugin` from
   `SwiftLintPlugins` so every target fails the build on violation — **after**
   rules exist and are green. Plugin adoption is a separate, dependency-affecting
   phase (`Package.swift` requires **explicit user approval**).
3. **Until a custom binary exists:** ship all F1/F2 items in root
   `.swiftlint.yml` and run `swiftlint` in `git-commit` / CI (already the
   lightweight path).

### 7.2 Nested configs

Recommended layout (illustrative):

```text
.swiftlint.yml                 # core + Embedded production bans
Sources/OpticsMacros/
  .swiftlint.yml               # child: disable Embedded bans; enable macro rules
Tests/
  .swiftlint.yml               # already exists — testing rules
```

Child configs avoid one-size-fits-all false positives between macro and
runtime code.

### 7.3 Severity policy

| Class | Severity | Rationale |
|---|---|---|
| Evolution residues, Embedded hard bans, ownership footguns | **error** | Already project law |
| Organization (method length, no-param→property) | **error** after cleanup; **warning** during migration | Migration window |
| UI / test style preferences | **warning** or path-limited | Preference, not law |
| `nonisolated(unsafe)` / `@unchecked Sendable` | **warning** (or escalate when inventory empty) | Explicit plan justification |

Package treats warnings as errors in Swift; SwiftLint should use **`strict:`**
only once the enabled set is clean, or CI can run `swiftlint --strict`.

---

## 8. Prioritized roadmap (for a future plan)

### Phase P0 — Document & inventory (this design)

- [x] Feasibility pass over `swift/**` standards
- [ ] (Plan) Baseline `swiftlint` violation count on `Sources` / `Tests` with
      proposed rule set dry-run

### Phase P1 — Zero-cost / YAML-only (F1–F2) — **highest ROI**

Enable or add without custom binaries:

1. **`legacy_objc_type`** (opt-in) — Foundation bridge ban.
2. **`private_swiftui_state`** — when UI appears.
3. Expand **`custom_rules`** denylist:
   - `Mirror(`, `\btype\s*\(\s*of\s*:`, `@objc`, `: NSObject`, `#selector`,
     `@dynamicMemberLookup`, `@dynamicCallable`
   - `DispatchQueue`, `DispatchSemaphore`, `OperationQueue`, `NSLock`,
     `Thread.detach`
   - `AnyHashable`, `AnySequence`, `AnyCollection`, `AnyIterator`
   - `import Combine` (exists), plus Evolution import/type names
   - `\.tab\b` on macro/syntax paths
   - Test target: `import XCTest`, `XCTAssert`
4. Revisit **`function_body_length`**: either re-enable as a coarse warning
   (e.g. 40/60) **or** leave disabled until F3 executable-line rule lands —
   do not pretend stock counting equals §2.1.
5. Align **Tests `file_length`** with ≤400 standard if that standard is binding.

**Effort:** low. **Rigor:** medium (regex limits). **Dependency approval:** none
if Homebrew SwiftLint remains.

### Phase P2 — Native SwiftSyntax rules (F3) — **rigor upgrade**

Implement a small set of project rules (names illustrative):

| Rule id | Standard |
|---|---|
| `ikp_no_untyped_throws` | Typed throws only |
| `ikp_no_existential_any` | No `any P` (with allow-list file/attribute) |
| `ikp_no_parameter_function_as_property` | §2.3 |
| `ikp_no_toplevel_function` | §2.4 |
| `ikp_no_static_syntax_builder` | §4.4.7 (macro/syntax paths) |
| `ikp_executable_body_length` | §2.1 with executable-line counting |
| `ikp_no_swiftsyntax_extension_in_macros` | §13.3 analogue |
| `ikp_prefer_expect_no_difference` | Testing equality assertions |
| `ikp_no_stringly_macro_emission` | No `"""` expansion returns (tuned) |

**Effort:** medium–high (rule tests, allow-lists, nested configs).
**Dependency approval:** required if vendoring SwiftLintPlugins or a rules
package into `Package.swift`.

### Phase P3 — Plugin delivery & strict CI

- Add build-tool plugin **after** P1/P2 are clean on all targets.
- `swiftlint --strict` in commit gate for Swift paths.
- Document `// swiftlint:disable:this` exception process → links to
  `governance/01-ExceptionProcess.md`.

### Phase P4 — Optional analyzer / type-aware (F4)

Only if P2 still leaves ownership-annotation gaps:

- Parameter ownership completeness using type-checked AST.
- Class-instantiation heuristics.

Expect slower CI and tighter coupling to compiler logs.

---

## 9. What should **not** become SwiftLint rules

Pushing these into SwiftLint creates noise or false confidence:

1. **~Copyable-by-default for large types** — layout + product judgment.
2. **Async-by-default** — preference, not a ban on sync helpers.
3. **Interface-over-examples / API self-description** — design review.
4. **Reuse-before-create, shared vs macro-specific placement** — architecture.
5. **Macro limitations catalog** — planning + compiler, not lint.
6. **Generated-code formatting and inlining matrices** — MacroTesting snapshots.
7. **Test coverage completeness, snapshot recording discipline** — process skills.
8. **Soft-deprecation scoping (“only mention APIs you edit”)** — agent behavior,
   not a file linter.
9. **Package.swift dependency approval** — human gate (already hard rule).
10. **Most SwiftUI invalidation architecture** — performance review.

These remain `coding-standards` + `code-review` / `phase-review` obligations.

---

## 10. Risks and mitigations

| Risk | Mitigation |
|---|---|
| Regex false positives (`any` in identifiers, `throws` in comments) | Prefer F3; use `match_kinds` / `excluded_match_kinds`; path filters |
| Macro targets need existentials / escaping | Nested `.swiftlint.yml`; never apply Embedded ruleset to macro impl |
| §2.1 executable-line vs stock line count | Do not claim compliance with stock rule; implement F3 or document delta |
| Custom SwiftLint binary drift from Homebrew 0.65 | Pin version; document install in first-time setup; CI uses same pin |
| Allow-list rot for Evolution names | Generate denylist from `Evolution.md` in a script (bash-5) as part of plan |
| Agent over-reliance on lint | Keep standards prose; lint is necessary but not sufficient |
| `Package.swift` plugin dependency | Explicit user approval before any edit |

---

## 11. Summary matrix (condensed)

| Area | Mostly automatable? | Best vehicle |
|---|---|---|
| Embedded token bans (`Mirror`, GCD, `@objc`, type-erasers) | **Yes** | F2 now → F3 for `any` / throws |
| Existentials & typed throws | **Yes** | F3 |
| Code organization (§2.1–2.4, static builders) | **Yes** | F3 |
| Ownership / ~Copyable defaults | **No** | Review (+ optional weak F3/F4 later) |
| Type-safety preferences | **No** | Review |
| Syntax target architecture | **Partial** | F3 path rules + Package review |
| Macro emission style & trivia helpers | **Partial** | F2/F3 on generators; snapshots for output |
| Macro `names:` / limitations | **Compiler / process** | Not SwiftLint |
| Testing framework choice & CustomDump equality | **Partial** | F2/F3 |
| Test strategy & coverage checklists | **No** | Skills / review |
| SwiftUI structure & observation architecture | **Mostly no** | Review; F1 `private_swiftui_state`; few F2/F3 anti-patterns |
| Evolution removed symbols | **Yes** | F2 (+ compiler) |
| Build-tool **plugin** delivery | **Yes (later)** | After rules are clean |

**Bottom line:** A substantial minority of Swift standards — especially
**prohibitions** (Embedded, Evolution, organization shape) — are good SwiftLint
candidates. Preferences, architecture, ownership defaults, and generated-code
aesthetics are not. The highest rigor path is **F3 native rules + nested
configs**, with **F1/F2 YAML** as an immediate partial shield; the SPM
**plugin** is a delivery mechanism, not a substitute for writing those rules.

---

## 12. Suggested acceptance criteria for a follow-up plan

1. Every `swift/**` standard section has a row in a living enforcement table
   (`lint` / `test` / `review` / `compiler`) checked into docs or the skill.
2. P1 YAML rules land with zero unexplained violations on `Sources` and `Tests`.
3. At least the P2 core set (`untyped throws`, `any` existentials, no-param
   functions, top-level functions) ships with unit tests for the rules.
4. Macro targets remain Embedded-exempt via nested config.
5. No `Package.swift` dependency change without recorded user approval.
6. Exception process documents how to disable a rule at call site and when that
   requires governance approval.

---

## 13. References

- `.claude/skills/coding-standards/SKILL.md` and `references/swift/**`
- `Evolution.md`
- Root `.swiftlint.yml`, `Tests/.swiftlint.yml`
- [SwiftLint documentation](https://realm.github.io/SwiftLint/) — custom regex
  rules; Swift custom rules via Bazel-built binary; `SwiftLintPlugins` build-tool
  plugin
- SwiftLint 0.65.0 built-in rules surveyed locally (`swiftlint rules`), including
  `legacy_objc_type`, `private_swiftui_state`, `function_body_length`

---

## Baseline inventory (Phase 1 capture)

**Capture date:** 2026-07-30  
**SwiftLint:** 0.65.0  
**Config:** root `.swiftlint.yml` with D7 Example path excludes; nested `Tests/.swiftlint.yml` parent inheritance unchanged.

### D7 excludes added (config-only; no new rules)

| Path | Role |
|---|---|
| `Sources/ExampleModels` | Shared demo models |
| `Sources/GADTExamples` | GADT examples |
| `Sources/InductiveCasePathExamples` | CasePath examples |
| `Sources/InductiveKeyPathExamples` | KeyPath examples |
| `Sources/KeyPathAlgebraExamples` | Algebra examples |

### Lint run summary

| Metric | Value |
|---|---|
| Files linted | 96 |
| Violations (total) | 0 |
| Serious / error | 0 |
| Counts by rule id | *(empty — no violations)* |
| Paths under `Sources/*Examples*` / `ExampleModels` in report | **none** (exclude verified) |

### Pre-existing issues on included paths

None at capture time: `swiftlint lint` reported zero violations on all included
`Sources/` (non-Example) and `Tests/` paths under the then-current rule set
(`function_body_length` still disabled; no new denylist rules yet). Later phases
measured delta against this zero baseline.

---

## P1 enforcement table (landed)

Mechanical enforcement after plan
`2026-07-30-swiftlint-yaml-low-hanging-fruit-enforcement`. Scope is **included**
paths only — D7 excludes all Example / ExampleModels trees from SwiftLint.

| Standard / residue | Enforcement | Config / rule id | Notes |
|---|---|---|---|
| `import Combine` | lint (error) | `no_combine_import` | pre-existing |
| `Any` type tokens | lint (error) | `embedded_swift_no_any` | pre-existing |
| `[AnyKeyPath]` | lint (error) | `no_any_keypath_array` | Evolution / Plan 2.2 |
| `nonisolated(unsafe)` | lint (warning) | `no_nonisolated_unsafe` | pre-existing |
| `@unchecked Sendable` | lint (warning) | `no_unchecked_sendable` | pre-existing |
| `[weak self]` | lint (error) | `no_weak_self_closure` | pre-existing |
| `deinit` | lint (error) | `no_deinit` | pre-existing |
| `import InductiveKeyPathMacros` | lint (error) | `no_inductive_keypath_macros_import` | Phase 2 / Evolution |
| Flat GADT constructor names | lint (error) | `no_flat_gadt_constructor_names` | Phase 2 / Evolution 0.2.7 |
| `LensTypes` / `PrismTypes` / `OpticPathTypes` / `OpticTypes` | lint (error) | `no_removed_optic_protocol_types` | Phase 2 / Evolution 0.2.8 |
| `Mirror(`, `type(of:)` | lint (error) | `no_mirror_reflection`, `no_type_of_reflection` | Phase 3 / embedded |
| `@objc`, `NSObject`, `#selector` | lint (error) | `no_objc_attribute`, `no_nsobject`, `no_selector` | Phase 3 / embedded |
| `@dynamicMemberLookup`, `@dynamicCallable` | lint (error) | `no_dynamic_member_lookup`, `no_dynamic_callable` | Phase 3; CasePath `Case` uses scoped disable (library API) |
| GCD / locks / `Thread.detach` | lint (error) | `no_gcd_and_locks` | Phase 3 / embedded |
| `AnyHashable` / `AnySequence` / `AnyCollection` / `AnyIterator` | lint (error) | `no_type_erasers` | Phase 3 / embedded |
| `.tab` in macro/syntax sources | lint (error) | `no_static_syntax_tab` | Phase 3; path-limited |
| `import XCTest`, `XCTAssert*` | lint (error) | Tests: `no_xctest_import`, `no_xctassert` | Phase 4 |
| Method body length | lint (warn 20 / err 25) | stock `function_body_length` | Plan `2026-08-12-bash-and-swift-size-limit-enforcement`: coarse net landed; stock line count ≠ §2.1 executable lines |
| Test file length | lint (warn 400 / err 500) | Tests `file_length` | Phase 6 |
| Example / ExampleModels demos | **excluded** | D7 path excludes | Not production lint law |
| `legacy_objc_type`, `private_swiftui_state` | off | — | D3 deferred |
| Native SwiftSyntax rules / plugin / analyzer | review / deferred | — | Design P2–P4 |

**Still review-only (not claimed by the coarse net):** precise executable-line body
length (§2.2), §2.3/§2.4, untyped throws, existential `any`, organization shape rules,
and remaining F3 native-rule targets.

---

## Revision history

| Date | Change |
|---|---|
| 2026-07-30 | Initial feasibility design from full `swift/**` standards pass |
| 2026-07-30 | Phase 1: baseline inventory + D7 Example excludes |
| 2026-07-30 | Phase 7: P1 landed status + enforcement table |
