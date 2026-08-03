# Design: Skill-meta coalescence (`skill-*` → hub, evolve toward multi-command)

> **Status:** draft for review (brainstorm 2026-08-02)  
> **Scope:** `skill-creator`, `skill-review`, `skill-graph` only  
> **Approach:** **C then evolve toward B** — hub package + thin leaves first; optional single multi-command surface later  
> **Primary pain:** shared law / single package (drift between dimensions, criteria, SDO, scripts)  
> **Non-goals:** coalescing `plan-*`, `wiki-*`, `gitpr-*` in this design (pattern may generalize later)

---

## 1. Problem

Today the skill meta-tooling family is three standalone skills:

| Skill | Owns today |
|---|---|
| `skill-creator` | Four quality **dimensions** (trade-offs), SDO authoring law, creation process |
| `skill-review` | Enforceable **criteria**, signals scripts, fast/deep review, post-step graph refresh |
| `skill-graph` | Invocation topology, focus-graph scripts, categories |

They are already coupled in prose (creator points at review criteria; review points at dimensions; review invokes graph scripts) but **law and scripts are multi-homed**. That invites drift (criteria vs creator checklist, RULE_FAMILIES vs criteria sections, graph paths hardcoded in review).

Users and maintainers also experience them as **one domain with verbs** (`create` / `review` / `graph`), analogous to CLI subcommands — not three unrelated products.

### Constraints (must preserve)

| Concern | Meaning for this design |
|---|---|
| **Discoverability** | Agents still select the right verb for the right intent (SDO WHEN-only descriptions) |
| **Utility** | Create, review, and graph remain complete and correct when invoked |
| **Efficiency** | Progressive disclosure: do not load authoring essays to refresh a local graph |
| **Improvability** | Criteria/signals/scripts change in one place; workflows stay dual-dispatch clean |

---

## 2. Goals

1. **Single package owns skill-meta law** — dimensions, SDO, enforceable criteria, categories, shared scripts.
2. **No conflation of dimensions vs gates** — keep the vocabulary split that skill-review already documents.
3. **Thin discoverable entrypoints** during migration so existing `/skill-review` call sites and AGENTS maps keep working.
4. **Explicit path to multi-command UX** (`/skill create|review|graph`) without requiring it on day one.
5. **Mechanism stays in scripts/workflows** — hub is not a second copy of review prose.

### Non-goals

- Merging `script-extract` / `workflow-promote` into the hub (they consume skill-review signals; leave as separate orch skills unless a later plan expands scope).
- Changing SDO rules themselves (third person, WHEN-only, ≤500 chars) — only where they live.
- Auto-promoting every skill family to multi-command in one plan.

---

## 3. Recommended shape (C → B)

### Phase model

| Stage | Name | What exists |
|---|---|---|
| **C0** | Hub package + shared law move | New package directory; criteria/SDO/dimensions/categories + scripts live under hub; leaves become thin routers |
| **C1** | Call-site + map update | AGENTS/CLAUDE skill map, git-commit gates, workflow paths, skill-graph edges |
| **B** | Optional multi-command primary | Hub `SKILL.md` is the preferred entry; leaves become deprecated stubs or removed after a stability window |

**B is not automatic.** Exit criteria for starting B: hub stable for ≥1 land cycle; no path dualism bugs; description false-positive rate acceptable if measured qualitatively in dogfood.

---

## 4. Package layout (C0)

Canonical name: **`skill-meta`** (directory `.claude/skills/skill-meta/`).

Rationale: avoids collision with the English word “skills” as a generic, and reads as “meta-tooling for skills.” Alternate rejected: `skills` (too generic for SDO).

```text
.claude/skills/skill-meta/
├── SKILL.md                 # hub map + optional verb router (C0: map; B: full router)
├── references/
│   ├── dimensions.md        # four quality dimensions (from skill-creator)
│   ├── sdo.md               # SDO law (from skill-creator)
│   ├── failure-type-matching.md
│   ├── criteria.md          # enforceable rules (from skill-review)
│   ├── categories.md        # graph categories (from skill-graph)
│   ├── verbs/
│   │   ├── create.md        # create process (body extracted from skill-creator)
│   │   ├── review.md        # review process (from skill-review)
│   │   └── graph.md         # graph process (from skill-graph)
│   └── fast-agent-brief.md  # review fast mode
├── scripts/
│   ├── skill-signals.sh
│   ├── decision-signals.sh
│   ├── check-rule-families-sync.sh
│   ├── find-edges.sh
│   ├── graph-stale.sh
│   └── generate-focus-graph.sh
└── tests/                   # move skill-review fixtures that gate criteria/signals

.claude/skills/skill-creator/SKILL.md   # thin: WHEN + “load skill-meta / verbs/create”
.claude/skills/skill-review/SKILL.md    # thin: WHEN + deep dual-dispatch + “load skill-meta / verbs/review”
.claude/skills/skill-graph/SKILL.md     # thin: WHEN + “load skill-meta / verbs/graph”
```

**Invariant:** Leaves must not restate dimensions or criteria beyond one-line pointers.  
**Invariant:** `skill-review` deep mode still dual-dispatches `skill-review` workflow by **workflow name** (stable); workflow bodies load criteria from hub path.

---

## 5. Discovery model (SDO)

### C0–C1 (hub + thin leaves)

| Entry | `description:` WHEN shape |
|---|---|
| `skill-creator` | create / update / improve skill description / SDO audit triggers (unchanged intent) |
| `skill-review` | review / audit / check skill quality / SDO compliance |
| `skill-graph` | visualize / graph skill dependencies |
| `skill-meta` | hub only: “navigate skill meta-tooling law; shared criteria/dimensions/scripts” — not a substitute for verb leaves |

Three specialized descriptions preserve **discoverability**. Hub description is narrow so agents do not open the hub for every “create a skill” intent (utility + efficiency).

### Stage B (multi-command primary)

Hub description becomes a **union of WHEN triggers** carefully curated under 500 chars, e.g. third-person triggers for create *or* review *or* graph. Verb is selected from `$ARGUMENTS` / first token after skill name.

Leaves either:

- stay as **alias stubs** (recommended for one release), or  
- are deleted once AGENTS.md and all call sites use hub only.

**Rejected:** One fat description that narrates HOW create/review/graph work (SDO violation; efficiency loss).

---

## 6. Progressive disclosure & efficiency

| Load level | Content |
|---|---|
| Metadata | Leaf or hub name + WHEN description |
| Verb body | `references/verbs/<verb>.md` only for that verb |
| Shared law | Loaded when authoring or reviewing (dimensions / criteria), not for pure graph-stale checks |
| Scripts | Invoked by path; not inlined |

**Graph refresh** (today’s skill-review post-step) continues to call scripts directly — no need to load `verbs/create.md`.

---

## 7. Utility contracts (verbs unchanged in meaning)

| Verb | Must still do |
|---|---|
| **create** | Anatomy, SDO, process steps 1–6, verification-skill placement lens, point at review for gates |
| **review** | Fast agent brief + deep workflow dual-dispatch; criteria + signals; post-step graph refresh |
| **graph** | Full/focus graph via scripts; categories from hub `categories.md` |

No intentional behavior change in C0 beyond path moves and thin leaves.

---

## 8. Improvability

| Artifact | Single owner after C0 |
|---|---|
| Four dimensions | `skill-meta/references/dimensions.md` |
| SDO | `skill-meta/references/sdo.md` (+ failure-type table) |
| Enforceable criteria | `skill-meta/references/criteria.md` |
| Graph categories | `skill-meta/references/categories.md` |
| Signals / rule-family sync | `skill-meta/scripts/*` |
| Deep review fan-out | workflows still named `skill-review` (stable); paths inside updated |

`check-rule-families-sync.sh` continues to lock workflow rule lists to criteria section order — paths updated to hub.

---

## 9. Migration plan (implementation phases — for later plan-create)

Order is deliberate: **move law before UX**.

1. **Create `skill-meta` skeleton** + move references/scripts with git mv where possible.  
2. **Rewrite three leaves** to thin routers (no law duplication).  
3. **Update workflows, tests, AGENTS/CLAUDE maps, skill-graph edges.**  
4. **Dogfood:** create a tiny fixture skill; run review fast+deep; regenerate focus graph.  
5. **(Optional, separate plan or late phase) Stage B:** hub router as preferred invocation; deprecate leaves.

Rollback: leave leaves’ full bodies in git history; hub can be deleted if abandoned before call-site cutover completes.

---

## 10. Risks & mitigations

| Risk | Mitigation |
|---|---|
| Dual path drift during C0 | CI/script-review: leaf body must not contain criteria tables; only pointers |
| Broken absolute paths in bats/workflows | `check-rule-families-sync` + skill-review tests in same PR as move |
| Hub description steals create/review triggers | C0 hub WHEN is map-only, not verb union |
| Stage B description bloat | Hard 500-char budget; measure false opens in dogfood before deleting leaves |
| Graph edge finder misses renames | Keep leaf directory names through C1; B renames only after edges inventory |

---

## 11. Explicit non-changes

- Dual-dispatch contract for `skill-review` workflow **name** stays.  
- Four dimensions remain judgment; criteria remain gates.  
- No requirement that every domain (`plan-*`, `wiki-*`) migrate in lockstep.

---

## 12. Success criteria

- [ ] One filesystem package owns criteria + dimensions + SDO + graph categories + meta scripts.  
- [ ] `/skill-review` (or thin leaf) still runs fast + deep with same enforceable semantics.  
- [ ] `/skill-creator` guidance still teaches dimensions without embedding criteria thresholds.  
- [ ] Graph scripts path-stable via hub; local focus graphs still CURRENT after review.  
- [ ] AGENTS skill map documents hub + leaves (and later B retirement).  
- [ ] No SDO regression: leaf descriptions remain WHEN-only, ≤500 chars, third person.

---

## 13. Open questions (non-blocking for design approval)

1. Exact directory name: `skill-meta` (this doc) vs `skill` — settle at plan-create.  
2. Whether `script-extract` / `workflow-promote` later **cite** hub decision-signals only, or move under hub — out of scope for C0.  
3. Whether Stage B uses slash UX `/skill review` vs host-native multi-skill only — harness-dependent; document both.

---

## 14. Spec self-review

| Check | Result |
|---|---|
| Placeholders | None intentional |
| Contradictions | Dimensions vs criteria split preserved throughout |
| Ambiguity | Stage B optional with exit criteria; C0 required |
| Scope | skill-* only; plan/wiki families out |
| YAGNI | No auto-merge of script-extract/workflow-promote |

---

## 15. Next step

After human review of this file: invoke **`plan-create`** for an implementation plan (release kind **patch** tooling), not implementation in the brainstorm session.
