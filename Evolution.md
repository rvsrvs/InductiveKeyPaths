# InductiveKeyPath — Evolution

This document records hard migration constraints — constructs that were valid in a
prior version and are now errors. All items listed here are **build errors** in the
current package. Do not use them.

---

## Import Path Migration (0.2.3 — Plan 2.3)

Prism types and operators were moved out of `InductiveKeyPath` and `KeyPathAlgebra`
into dedicated targets. Importing the old modules for these symbols is now an error.

| Symbol(s) | Old import | New import |
|:--|:--|:--|
| `InductiveCasePath`, `InductiveCasePathElement` | `import InductiveKeyPath` | `import InductiveCasePath` |
| `PrismPathAlgebra` operators (`>=~`, `<=~`, `>~`, `<~`, `~=`, `classify`) | `import KeyPathAlgebra` | `import CasePathAlgebra` |
| Mixed-path operators (`>=~?`, `<=~?`, `>~?`, `<~?`, `~=?`, `classifyMixed`) | `import KeyPathAlgebra` | `import OpticsAlgebra` |
| `@Prism` macro | `import InductiveKeyPathMacros` | `import OpticsMacros` |

**Do not** `import InductiveKeyPath` for prism types — they no longer live there.
**Do not** `import InductiveKeyPathMacros` — the target was renamed to `OpticsMacros`.

No re-export shims are provided. Callers must update their import statements.

---

## GADT Constructor Renaming (0.2.7 — Plan 2.7)

The flat top-level GADT constructor names were moved into caseless namespace enums.
Using the old flat names is now an error.

| Construct | Prohibited since | Use instead |
|---|---|---|
| `InductiveKeyPathLeaf` | 0.2.7 | `InductiveKeyPath.Leaf` |
| `InductiveKeyPathBranch` | 0.2.7 | `InductiveKeyPath.Branch` |
| `InductiveCasePathLeaf` | 0.2.7 | `InductiveCasePath.Leaf` |
| `InductiveCasePathBranch` | 0.2.7 | `InductiveCasePath.Branch` |

**Do not** use the flat names — they no longer exist as top-level types.
The namespace enums (`InductiveKeyPath`, `InductiveCasePath`) are caseless and not
instantiable; they serve purely as namespaces for their nested constructor structs.

---

## Protocol Stack Removal (0.2.8 — Plan 2.8)

The four protocol types and associated overloads were removed as part of the `@Lens`
and `@Prism` macro rework. The GADT encoding in `DependentTypes<D>` makes them
unnecessary — all intermediate types are preserved in `D`'s type parameters.

| Construct | Prohibited since | Use instead |
|---|---|---|
| `LensTypes` | 0.2.8 | `DependentTypes where D: InductiveKeyPathElement` |
| `PrismTypes` | 0.2.8 | `DependentTypes where D: InductiveCasePathElement` |
| `OpticPathTypes` | 0.2.8 | Removed — no replacement; use GADT element protocols |
| `OpticTypes` | 0.2.8 | Removed — no replacement; use GADT element protocols |
| `@Lens(keyPath:names:)` | 0.2.8 | `@Lens(keyPath:)` — no nested structs to name |
| `@Prism` `Prisms` namespace | 0.2.8 | `{CaseName}Path` structs directly on enum extension |
| `{CaseName}Node` struct suffix | 0.2.8 | `{CaseName}Path` |

**Do not** define or import `LensTypes`, `PrismTypes`, `OpticPathTypes`, or `OpticTypes`.
**Do not** use `@Lens(keyPath:names:)` — the `names:` overloads no longer exist.
**Do not** access case paths via `{EnumType}.Prisms.{caseName}` — use `{EnumType}.{CaseName}Path.value`.

---
