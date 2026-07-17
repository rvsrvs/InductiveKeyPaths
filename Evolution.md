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
