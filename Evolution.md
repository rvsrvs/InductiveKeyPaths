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
