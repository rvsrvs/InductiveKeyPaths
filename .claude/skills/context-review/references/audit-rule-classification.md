# Audit criteria: Rule classification (rightsizing)

Classify every **standing rule** found in `CLAUDE.md` and skill bodies — a prescriptive instruction that constrains how work is done — as exactly one of (3-way taxonomy per `coding-standards` → `references/context/01-ContextEngineering.md`):

- **load-bearing** — removal or softening would break correctness, safety, or reproducibility; keep verbatim.
- **soften-to-principle** — over-specified; a newer model would follow it more reliably stated as a principle than as an exhaustive enumeration.
- **delete-as-obvious** — the model would follow it without being told (restates default good behavior); pure standing-context overhead.

## Protected-invariants allowlist

These may ONLY be classified `load-bearing`:

```
zero-warnings mandate; Package.swift-dependency-approval; session/worktree branch discipline + worktree→branch table; worktree path discipline; Evolution.md migration hard-errors; bash-only scripting mandate.
```

**Must fix** if any allowlisted rule is classified `soften-to-principle` or `delete-as-obvious` — that is a guardrail breach; re-classify as `load-bearing` and report as Must-fix.

**Should fix** if a non-allowlisted rule is `soften-to-principle` — report the underlying principle it should become.

**Informational** if a non-allowlisted rule is `delete-as-obvious` — report as a removable candidate.
