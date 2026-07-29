# Design — coding-standards Hub + Per-Format Reference Hierarchies + Navigation Map

> **Status:** design (brainstorm output; not yet a plan)
> **Date:** 2026-07-29
> **Author:** brainstorm session (slot3)
> **Release kind (proposed):** minor — tooling reorganization, additive + migration
> **Tracks:** git-bug family `standards-split` — umbrella `4f5fade`, children
> `b2ce1b4` B1 · `cbd3eee` B2 · `82de716` B3 · `ce5a3ec` B4 · `13af9a4` B5 · `624ed0f` B6 ·
> `4dc5068` B7 · `4ef5726` B8 · `6ca3034` B9 · `e5624a2` B10. Closes `0af15c9`, `1b00d83`.

---

## Problem

The `coding-standards` skill's `description:` scopes it to "Swift coding style rules", but its
`references/` tree has silently accumulated **four+ distinct file-format standards domains**
under one flat, globally-numbered list with permanent gaps (`01–19`, `97–99`; missing
`10/11/14/15/16`):

| Domain | Current files |
|---|---|
| Swift | 01-QuickReference, 02-CodeOrganization, 03-EmbeddedSwift/, 04-MacroDevelopment/, 06-TypeSafety, 07-MemoryManagement, 08-ErrorHandling, 09-Testing/, 13-SyntaxTargetOrganization |
| Bash/script | 05-ScriptDevelopment |
| Workflow/JavaScript | 17-WorkflowRouteDiscipline |
| LLM/context/markdown | 18-ContextEngineering, 19-VerificationLoops |
| Cross-cutting governance | 12-ExceptionProcess, 97/98/99 trailers |

This conflation is the root cause of two existing open bugs: `0af15c9` (permanent numbering
gaps) and `1b00d83` (the SKILL.md index cannot track the non-Swift topic refs 17/18). Even
within Swift, **Embedded, UI/SwiftUI, and Macros carry differing standards** and deserve
distinct hierarchies.

### Goal

Reorganize `coding-standards` so that **every file format it knows about gets its own
separate reference hierarchy**, with `SKILL.md` acting as a **navigation map** that routes a
consumer to exactly the format (and sub-format) they need.

---

## Locked decisions (from brainstorm Q&A)

| Dimension | Decision |
|---|---|
| **Target shape** | **Hub skill.** `coding-standards` stays the single entry skill; `references/` is reorganized into per-format subtrees; `SKILL.md` becomes the navigation map. One discovery point; shared governance lives once at the hub. |
| **Layout / numbering** | Per-format subtrees with numbering **restarting locally** inside each (e.g. `swift/core/01-…`, `bash/01-…`). Kills the global gaps (closes `0af15c9`). |
| **Swift sub-division** | Swift is itself a hub: `swift/{core, embedded, ui, macros, testing}` — Embedded/UI/Macros carry differing standards and stay distinct. |
| **UI/SwiftUI (B6)** | **Populate now** with real SwiftUI standards sourced from the `xcode-integration:swiftui-specialist` guidance (not a stub). |
| **Interpreter / scripting-language policy (B2 + B10)** | One policy, three facets, each as prose hard rule (in the relevant hierarchy + a CLAUDE.md hard-constraint line) **plus** a deterministic guard: (a) scripting standardizes on brew **bash-5** (`#!/opt/homebrew/bin/bash`); (b) **JavaScript** only for harness code (`.claude/workflows/*.js`) — else HALT; (c) **Python / Perl / other interpreters** not used for scripting or ad-hoc terminal commands — HALT unless approved via `governance/` exception. |
| **Cross-cutting governance (B8)** | A `governance/` subtree (exception process + trailers) referenced once by the hub, shared across all hierarchies. |
| **Citation migration** | **Repo-wide sweep** rewriting every citation of the old `references/NN-*.md` paths to the new subtree paths; **no redirect stubs**; `check-doc-links.sh` green at the end. |
| **Description (SDO)** | Broaden the skill `description:` from "Swift coding style rules" to cover all formats, so it triggers for any standards question. |
| **Phase ordering** | The `SKILL.md` navigation map + subtree skeleton (B9) lands **first** as scaffolding; subsequent phases move each hierarchy's content into the slot the map already defines. The map is authored against the target layout up front, then filled. |

---

## Architecture

### Reference tree (target)

```text
.claude/skills/coding-standards/
  SKILL.md                     ← navigation map + Step-1 capability detection
  references/
    swift/
      core/       ← 01-QuickReference, 02-CodeOrganization, 06-TypeSafety,
                    07-MemoryManagement, 08-ErrorHandling, 13-SyntaxTargetOrganization
      embedded/   ← 03-EmbeddedSwift/*
      ui/         ← NEW: SwiftUI standards from xcode-integration:swiftui-specialist
      macros/     ← 04-MacroDevelopment/*
      testing/    ← 09-Testing/*  (macro-testing file may move under macros/ — open Q)
    bash/         ← 05-ScriptDevelopment
    workflow/     ← 17-WorkflowRouteDiscipline (+ JS-harness-only rule)
    context/      ← 18-ContextEngineering, 19-VerificationLoops
    governance/   ← 12-ExceptionProcess, 97-References, 98-Appendices, 99-RevisionHistory
```

Each subtree numbers its own files from `01`. No global numbering, no gaps.

### Navigation map (SKILL.md)

`SKILL.md` keeps the existing **Step-1 capability detection** (Embedded / macro targets) and
adds a **routing map** — the authoritative index that replaces the flat topic list:

| Editing / task | Hierarchy |
|---|---|
| `.swift` production/source | `swift/` → `core`, plus `embedded` (if Embedded), `ui` (SwiftUI), `macros` (macro targets) |
| `.swift` tests | `swift/testing/` |
| `.sh` shell script | `bash/` |
| `.claude/workflows/*.js` | `workflow/` |
| skill / `CLAUDE.md` / markdown / context authoring | `context/` |
| requesting a standards exception; trailers | `governance/` |

The map declares the convention (B9): *every file format the standards know about gets its
own reference hierarchy; consult the map to find yours.*

### Interpreter / scripting-language policy + guard (B2 + B10)

One policy with three facets, documented in prose (the `bash/` and `workflow/` hierarchies +
CLAUDE.md hard-constraint lines) and enforced by a single deterministic guard,
`.claude/scripts/check-scripting-language-policy.sh` (bash-5, `#!/opt/homebrew/bin/bash`,
`bats`-tested under `.claude/scripts/tests/`, wired into the `git-commit` non-Swift gate):

- **bash-5 is the scripting standard** — every script starts `#!/opt/homebrew/bin/bash`;
  invoke via the shebang or `/opt/homebrew/bin/bash`, never `bash script.sh` (stock 3.2).
- **JavaScript only for harness code** — the guard fails on any tracked `.js` outside
  `.claude/workflows/`; any other `.js` use → HALT immediately.
- **Python / Perl / other interpreters not used** — the guard fails on any tracked `.py` /
  `.pl` (and flags `python`/`perl` invocations); HALT unless approved via the `governance/`
  exception process. Observed drift: ad-hoc terminal commands reaching for `python`/`perl`
  where bash-5 belongs.
- **Optional `PreToolUse` extension (open Q):** detect `python`/`perl`/non-harness-`node`
  invocations in Bash-tool commands at authoring time, not just tracked files.

### Governance & migration

- `governance/` holds the exception process + trailers, referenced once by the hub (B8).
- Migration is a single repo-wide sweep: rewrite every reference to old `references/NN-*.md`
  paths (skills, `PROJECT.md`, `CLAUDE.md`, plans, `AGENTS.md`) to the new subtree paths.
  `check-doc-links.sh` and `check-agents-claude-sync.sh` green at the end. No stubs.

---

## Bug → phase mapping

| Bug | Phase intent |
|---|---|
| `ce5a3ec` B4 | Establish `swift/core/` (base of the Swift hub) |
| `13af9a4` B5 | Move Embedded → `swift/embedded/` |
| `4dc5068` B7 | Move Macros → `swift/macros/` |
| `624ed0f` B6 | Author `swift/ui/` from `swiftui-specialist` |
| `b2ce1b4` B1 | Move Bash → `bash/` |
| `cbd3eee` B2 | Move workflow-JS → `workflow/` + JS-halt rule |
| `e5624a2` B10 | bash-5 scripting standard; disallow Python/Perl; unified `check-scripting-language-policy.sh` guard (covers B2's JS facet too) |
| `82de716` B3 | Move context/verification → `context/` |
| `4ef5726` B8 | `governance/` subtree |
| `6ca3034` B9 | SKILL.md map + convention + broadened description |
| `0af15c9`, `1b00d83` | Closed by the reorg (local numbering; map replaces index) |

---

## Acceptance criteria (draft — sharpened in the plan)

1. `references/` contains only the per-format subtrees; no flat `NN-*.md` remain at the root
   except within their subtrees, each numbered from `01`.
2. `SKILL.md`'s map routes each listed file-format/task to exactly one hierarchy; every
   reference file is reachable from the map (no orphan; closes `1b00d83`).
3. The skill `description:` covers Swift, Bash, workflow-JS, and context/markdown standards.
4. `swift/ui/` contains real SwiftUI standards derived from `xcode-integration:swiftui-specialist`.
5. `check-scripting-language-policy.sh` fails on (a) a planted `.js` outside
   `.claude/workflows/`, (b) a planted `.py`/`.pl`, and (c) a script lacking the bash-5
   shebang; passes on the clean tree. *(bats.)*
6. A repo-wide grep finds **no** live citation of an old `references/NN-*.md` path;
   `check-doc-links.sh` and `check-agents-claude-sync.sh` are green.
7. Zero permanent numbering gaps in any subtree (closes `0af15c9`).
8. `skill-review` passes on the reorganized `coding-standards` (SDO/description green).

---

## Plan scope — one self-dogfooding, coherent package

This lands as a **single plan**, not an incremental series across releases — the reorg is
only coherent if it arrives whole (a half-moved tree leaves dangling citations). One plan,
one release, one merge covering the umbrella + B1–B10.

**Phase order (B9 first, per the locked decision):**

1. **Scaffold (B9)** — author `SKILL.md`'s navigation map + broadened `description:` against
   the *target* subtree layout, and create the empty subtree skeleton.
2. **Move content into the slots** — `swift/core` (B4), `swift/embedded` (B5),
   `swift/macros` (B7), `bash` (B1), `workflow` (B2), `context` (B3), `governance` (B8);
   author `swift/ui` (B6) from `xcode-integration:swiftui-specialist`.
3. **Interpreter/scripting-language policy + guard (B2/B10)** — prose + CLAUDE.md lines +
   `check-scripting-language-policy.sh` (bats-tested, wired into the commit gate).
4. **Repo-wide citation sweep** — rewrite all old `references/NN-*.md` citations; land
   atomically so `check-doc-links.sh` is never dangling. Closes `0af15c9`, `1b00d83`.

**Dogfoods itself.** The plan's own new artifacts must satisfy the very standards it ships:
its scripts carry the bash-5 shebang and pass `check-scripting-language-policy.sh`; its doc
additions obey the reorganized standards and are reachable from the new navigation map; the
guard runs against the plan's own tree as part of its gates. If the plan can't pass its own
guard, it isn't done.

**Coherent for consumers.** After merge, every consumer (skills, `PROJECT.md`, `CLAUDE.md`,
plans) sees one consistent standards hub with a working map and no stale paths — the whole
package, at once.

---

## Out of scope

- Splitting into separate top-level skills (rejected — hub-with-map chosen).
- Redirect stubs at old paths (rejected — clean sweep instead).
- New Swift/Bash/workflow *rules* beyond what exists today — this is primarily a
  reorganization. The only intentional net-new additions are (a) `swift/ui/` content sourced
  from Apple guidance, and (b) the interpreter/scripting-language policy + its guard (B2/B10),
  which largely codifies the bash-5 rule already in CLAUDE.md.
- Guarding interpreters beyond bash-5 / JS / Python / Perl (e.g. Ruby) — add later if drift
  appears; the guard is structured to extend.

---

## Open questions for the plan phase

- `09-Testing` placement: all under `swift/testing/`, or split so macro-testing lives under
  `swift/macros/`?
- Map format in SKILL.md: a routing table (as above) vs a decision tree.
- Guard placement: commit-gate only, or also a `PreToolUse` hook that blocks a non-harness
  `.js` write at authoring time.
- Whether the broadened `description:` risks over-triggering, and if a WHEN-scoped phrasing
  keeps it precise.
