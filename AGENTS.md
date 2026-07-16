# AGENTS.md — Agent and Subagent Map

This file is a map, not a manual. It orients agents to what skills and patterns exist and
when to reach for each one. Details live in the referenced skills.

---

## Skills

| Skill | When to invoke |
|---|---|
| `/phase-implement` | Full phase workflow: orient → implement → build → review → commit → (final phase) PR |
| `/code-review` | After modifying Swift files, before marking a phase complete, or before a PR |
| `/coding-standards` | All code convention rules, rationale, and the exception process |
| `/git-commit` | Prepare and create a commit after code-review passes |
| `/git-push` | Push commits to the remote |
| `/gh-pr-create` | Create a pull request |
| `/gh-pr-review` | Gate CI and code-review before merge |
| `/gh-pr-merge` | Merge a reviewed PR; tags land on the master merge commit |
| `/plan-create` | Draft a new PlanN.md |
| `/plan-review` | Validate a PlanN.md before starting it |
| `/parallel-agents` | Fan out N independent subagents simultaneously |
| `/for-each` | Process items sequentially with fail-fast or resume support |
| `/phase-ledger` | Track phase progress at plan start and after each commit |

---

## Subagent dispatch patterns

Used by `/code-review` and other skills that fan out work. Full dispatch rules live in
the `code-review` skill.

| Pattern | When |
|---|---|
| `parallel-agents` | ≤ 10 files, independent dimensions, speed matters |
| `for-each` | > 10 files, fail-fast required, or resume needed |
| Hybrid | > 10 files + full effort: parallel dimension agents, each using `for-each` internally |

---

## Code-review dimension index

Read by `/code-review` at full effort. Reference paths are relative to
`.claude/skills/coding-standards/references/`.

| Dimension | Scope | Reference |
|---|---|---|
| `type-restrictions` | non-macro production | `03-EmbeddedSwift/01-TypeRestrictions.md` |
| `runtime-restrictions` | non-macro production | `03-EmbeddedSwift/02-RuntimeRestrictions.md` |
| `type-system` | non-macro production | `03-EmbeddedSwift/03-TypeSystemRestrictions.md` + `06-TypeSafety.md` |
| `concurrency` | non-macro production | `03-EmbeddedSwift/04-AdvancedRestrictions.md` |
| `code-organization` | non-macro production | `02-CodeOrganization.md` |
| `memory-management` | non-macro production | `07-MemoryManagement.md` |
| `error-handling` | non-macro production | `08-ErrorHandling.md` |
| `macro-codegen` | macro targets only | `04-MacroDevelopment/02-SwiftSyntaxCodeGeneration.md` + `03-FormattingStandards.md` + `04-InliningStandards.md` |
| `migration` | all targets | `Evolution.md` (repo root) |
| `testing` | test targets only | `09-Testing.md` + `10-Recording.md` |

Per-dimension key constructs are in the referenced files. Scope tag meanings, violation
report format, and dispatch detail are in the `code-review` skill.
