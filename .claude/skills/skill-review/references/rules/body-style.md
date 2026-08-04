# Body style

Flag second-person constructions as **Should fix**:

| Violation form | Compliant alternative |
|---|---|
| `You should run X` | `Run X` |
| `You must validate Y` | `Validate Y` |
| `You can use Z` | `Use Z` / `Z is available` |

When `VALE_AVAILABLE=yes`, `VALE_IMPERATIVE` (vale's Imperative rule) is the authoritative
second-person signal; `SECOND_PERSON_HITS` is the offline fallback. Any `VALE_ERRORS` are
prose-correctness failures (`AmbiguousRefs`, `Terminology`) that also block the commit gate —
flag them as **Should fix**; `VALE_FILLER` and `VALE_LEADINS` are **Informational**.
