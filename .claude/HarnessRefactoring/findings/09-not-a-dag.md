# F9 — The packs are not a DAG

*Plan §3.9. Found in review; changes [Rec B](../recommendations/B-pack-repos.md) and the
[sequence](../05-migration-sequence.md).* Up: [Findings index](README.md) · [Map](../README.md)

Enumerating every `.claude/skills/<name>` reference across all 71 SKILL.md files gives 25 cross-skill
edges. Nine cross pack boundaries, and three of those form cycles:

| Edge | Caller → callee | Kind |
|---|---|---|
| **core → meta** | `script-review`, `script-extract` → `skill-review/scripts/{check-portability,decision-signals}.sh` | **executable — inverts the stated DAG** |
| **core → plan-lifecycle** | `script-review` → `plan-archive/scripts/plan-index.sh` | **executable — inverts the stated DAG** |
| vcs → meta | `git-commit` → `skill-review/scripts/skill-signals.sh` | executable |
| knowledge → vcs | `wiki-ingest` → `git-commit/scripts/markdown-gate.sh` | executable |
| meta → swift | `workflow-review` → `coding-standards/references/workflow/…` | reference doc |
| meta → plan-lifecycle | `session-audit` → `issue-create` | prose |
| plan-lifecycle → meta | `plan-review` → `skill-review` | prose |
| plan-lifecycle → swift | `phase-implement` → `swift-project-rules` | prose |
| swift → plan-lifecycle | `swift-project-rules` → `phase-implement`; `code-review` → `issue-create` | prose |

`core → meta` and `core → plan-lifecycle` are the ones that matter. `core` is defined as the
substrate everything sits on, and it currently shells out to two packs *above* it. The single
biggest cause: `check-portability.sh` — the classifier the entire relocatability story runs on, and
a named input to `harness doctor` — lives inside the `skill-review` skill, i.e. in `meta`.

**Fix, before any extraction:** move `check-portability.sh`, `decision-signals.sh` and
`skill-signals.sh` into `core/scripts/`. Break `core → plan-archive` either by moving
`plan-index.sh` to core or by making `script-review` call it only when `plan-lifecycle` is
installed. The remaining six edges are legitimate upward or sibling calls and are satisfied by
[§3.10](10-plugin-root-insufficient.md)'s mechanism.

One dead reference surfaced in the same sweep: `skill-creator/SKILL.md` references
`.claude/skills/skill-name`, which does not exist. Fix or remove before extraction.

`stop-review-sweep` has zero *skill* callers and no Stop hook, but it is **not dead** — see
[§3.11](11-executable-index.md). It is reached through the generated executable index, which is a
fourth invocation path the `invocation:` taxonomy does not currently model.

---

**Leads to:** [Sequence step 1 — break the nine edges](../05-migration-sequence.md) ·
[Rec E — `harness doctor --cycles`](../recommendations/E-harness-cli.md) ·
[Rec B — the target graph is not yet true](../recommendations/B-pack-repos.md)
**Audit:** [H2 — blocker, full edge list](../audit/02-design-holes.md#h2--the-pack-decomposition-is-not-a-dag-blocker) ·
[C6 — the dead reference](../audit/03-corrected-facts.md#c6--one-dead-reference-and-one-false-alarm-i-raised)
