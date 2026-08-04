# Skill Review Criteria

The single source of truth for skill-review's **enforceable rules**. The fast path
distributes rule families across five parallel groups (see `references/fast-briefs/`); the
`--deep` workflow assigns one agent per rule family. Both modes read these criteria; to change
any threshold, edit `criteria.md`.

## Two vocabularies — do not conflate

| Vocabulary | Members | Role |
|---|---|---|
| **Quality dimensions (trade-offs)** | discoverability, usability, token efficiency, improvability | Authoring judgment in `skill-creator`. They compete; optimizing one often costs another. **Not** Must-fix gates and **not** scored by this review. |
| **Enforceable rules** | structure; description (SDO); body style; body content; interface over examples; resource focus & altitude; workflow shape (graphy-ness); complexity (scriptability + decomposition); verification-trigger reliability | Threshold/conformance checks in **`criteria.md`**. They do not trade off — a skill either meets them or gets findings. Deep mode assigns one agent per family; keep workflow lists in lockstep with the `##` sections below (excluding Verdict). |

Do not call a rule family a "quality dimension." Do not invent Must-fix findings for the four
trade-offs. If a design choice is a deliberate trade-off that still passes every rule, leave it.

Assume nothing about the skill's quality until it has been read. Run
`git rev-parse --show-toplevel` to establish `ROOT`; use absolute paths prefixed with `ROOT`.

## Standard references to load first

Load these as the **standard** (not review targets):

1. `<ROOT>/.claude/skills/skill-creator/SKILL.md` — four quality dimensions (trade-offs), SDO rules, body style, structure, and word budget.
2. `<ROOT>/.claude/skills/skill-creator/references/sdo.md` (full SDO examples) and `<ROOT>/.claude/skills/skill-creator/references/failure-type-matching.md` (failure-type/guidance-form table).

Then read the target `SKILL.md`, and enumerate and read every file under its `references/`,
`scripts/`, and `assets/` directories. Those bundled resources are **review targets** for
the resource-focus **rule**, distinct from the skill-creator references above.

## Deterministic signals first

Run the signals script and use its `KEY=VALUE` output as the objective basis for the
mechanical checks. Apply the thresholds below to those values; reserve judgment for the
ambiguous residue (e.g. whether trigger-only wording is *really* a workflow summary, or a
`you`-hit is inside a quoted example):

```bash
bash "$(git rev-parse --show-toplevel)/.claude/skills/skill-review/scripts/skill-signals.sh" <name-or-path>
```

Signal keys map to **rule families**:

| Keys | Rule family |
|---|---|
| `FRONTMATTER_PRESENT`, `NAME_MATCHES_DIR`, `DESCRIPTION_PRESENT`, `UNREFERENCED_RESOURCES` | Structure |
| `DESC_CHARS`, `DESC_THIRD_PERSON`, `DESC_NUANCE_HITS` | Description (SDO) |
| `SECOND_PERSON_HITS` | Body style |
| `BODY_WORDS`, `STEP_LABELS`, `STEP_SEQUENCE_OK`, `MAX_TABLE_ROWS`, `SECTIONS_OVER_300_WORDS` | Body content (map-not-a-manual) |
| `SHELL_FENCE_BLOCKS`, `SHELL_COMMAND_LINES`, `REPEATABLE_TOOL_HITS` | Body content (repeatable-process) |
| `SCRIPTABILITY_RUN` | Complexity (scriptability — dual of graphy-ness) |
| `AGENT_DISPATCH_HITS`, `LOOP_LANGUAGE_HITS`, `FANOUT_HELPER_REFS`, `AGENT_DETERMINISM_HINTS` | Workflow shape |
| `VALE_IMPERATIVE`, `VALE_FILLER`, `VALE_LEADINS`, `VALE_AMBIGUOUSREFS`, `VALE_TERMINOLOGY`, `VALE_ERRORS`, `VALE_WARNINGS` | Prose (body style + correctness) |
| `SECTION_COUNT`, `MAX_HEADING_DEPTH`, `PROSE_BRANCH_COUNT`, `RESOURCE_COUNT`, `INVOCATION_FANOUT` | Complexity (decomposition + promotion) |

Signals are heuristic — a hit is a candidate, not a verdict. Confirm each against the skill
text before flagging. Absent or zero signals still require reading the rule family they map to.

**Complexity cues.** `SECTION_COUNT`, `MAX_HEADING_DEPTH`, `PROSE_BRANCH_COUNT`, and
`RESOURCE_COUNT` gauge whether a skill does too much. A high combination (many sections,
deep nesting, many prose branches, several unrelated resources) is a **decomposition**
candidate — split the skill or extract references — and reinforces the map-not-a-manual and
resource-focus findings. `INVOCATION_FANOUT` alongside the workflow-shape signals reinforces
a **promotion** recommendation; `SCRIPTABILITY_RUN` reinforces an **extraction**
recommendation. These are cues weighed together, not fixed cutoffs.

The Complexity **rule** reports both directions a skill can drift into machinery that
belongs elsewhere: **graphy-ness** (multi-agent orchestration → `workflow-promote`) and its
dual **scriptability** (a deterministic mechanism run → `script-extract`).

## Structure

| Item | Required |
|---|---|
| `SKILL.md` exists with valid YAML frontmatter | Yes |
| `name:` field present and matches directory name | Yes |
| `description:` field present | Yes |
| All files referenced in SKILL.md body exist | Yes |
| Every bundled resource in `scripts/`, `references/`, `assets/` is referenced in SKILL.md | Yes |
| `version:` and `date:` present when body references specific tools, APIs, or framework versions | Informational |

Mark each as **Present**, **Missing**, or **Deviation**.

## Description (SDO)

| Rule | Check |
|---|---|
| Third person — starts with "This skill should be used when…" | |
| Triggering conditions only — no workflow summary, no capability list | |
| No nuance clauses — no "Do NOT use when…" | |
| Under 500 characters | |

Flag violations as **Must fix**. Quote the offending text and provide a compliant rewrite.

### Semantic matching precision (conditional)

SDO format rules gate *form* but not *retrieval power*. When the skill body addresses **error resolution, debugging, or technology-specific workarounds** — recognizable by specific error strings, "use when you encounter…" trigger phrases, or named framework/API behaviors — the description must include at least one concrete trigger marker beyond the skill's own name and category:

- Exact error string or symptom pattern (e.g. `PrismaClientKnownRequestError`, `ENOENT: no such file`)
- Named tool, framework, command, or API referenced in the body
- Specific scenario or symptom that would not be obvious from the category name alone

A problem-solving skill whose description remains at category level (e.g. "This skill should be used when debugging database connections") when the body contains specific error strings is **Should fix**. This check does **not** apply to process/workflow skills (e.g. `code-review`, `git-commit`, `skill-review`) whose trigger IS a category, user action, or workflow stage — those descriptions are correct at category level.

## Body style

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

## Body content

| Check | Standard |
|---|---|
| Word count | Under 2,000 words (3,000 max) |
| Map-not-a-manual | SKILL.md must navigate, not document. Look for: inline tables >8 rows, any section >300 words, agent briefs or prompt templates embedded verbatim, exhaustive option lists, or content duplicated between a Dispatch block and standalone steps. Each is a candidate for `references/`. |
| Repeatable-process | Steps that must execute identically every invocation belong in tooling, not prose. Decision order: (1) check whether a brew-installable CLI tool already does the job (`gh`, `jq`, `yq`, `rg`, `fd`, `lefthook`, `git-bug`, etc.) — if so, call it directly; (2) if no suitable tool exists, extract to `scripts/`. Classic example: `git-bug` replaces any custom issue-tracking script — install it once (`brew install git-bug`) and call it; don't reimplement issue queries in prose steps. Look for: numbered sequences of shell commands, grep/find/git patterns repeated across steps, file-existence or path-resolution logic, conditional branching described in prose ("if X then Y"), custom shell logic reimplementing JSON/YAML parsing, GitHub API calls, or bug/issue tracking, or any step labelled "always" / "never skip". Each is a candidate for tooling or `scripts/`. |
| Step numbering | Numbered steps must use sequential integers (0, 1, 2, …). Lettered or decimal sub-steps (0a, 5b, 5b.1) are not allowed — each step must get its own integer. Any non-sequential label is a **Must fix**. |
| Trigger phrases in body | Every `When to invoke` entry must produce a distinct, recognisable user signal |
| Announce line (if present) | Must match current skill name exactly |

Flag 1–2 map-not-a-manual signals as **Should fix**. Flag 3+ signals or body >2,000 words as **Must fix**. Flag 1 repeatable-process signal as **Should fix**. Flag 2+ repeatable-process signals as **Must fix**. Flag mismatched announce lines as **Must fix**. Flag any non-sequential step label as **Must fix**.

## Interface over examples

Prefer an expressive interface — a WHEN-only `description:`, precise parameter/field naming,
and structural hints — over embedded usage-example blocks that must be maintained in lockstep
with the skill. Flag an example block the interface or description could replace as **Should
fix**, recommending the interface change instead. This is advisory: an example that conveys
non-redundant structure the interface cannot express earns its tokens and is kept; never flag
it as **Must fix**. See `coding-standards` → `references/context/01-ContextEngineering.md` §18.6.

## Bundled-resource focus and altitude

Review every file under the target skill's `references/`, `scripts/`, and `assets/` for
single-concern focus and correct altitude — the map-not-a-manual principle applied to
bundled resources. SKILL.md navigates; each resource it points to must stay at one altitude
and cover one concern.

| Resource | Focus (one nameable concern) | Altitude (map-not-a-manual) |
|---|---|---|
| `references/*.md` | Covers a single concern. Flag if the title or opening sentence advertises ≥2 topics ("two topics…", "…and also…"), or `---`-separated sections share no common subject. | Is reference detail the SKILL.md navigates *to* — not workflow/overview prose that belongs in SKILL.md, and not two manuals fused into one file. |
| `scripts/*.sh` | Does one job. Flag a script bundling unrelated subcommands or mixing concerns (e.g. linting + path-resolution + issue-tracking). | Is executable logic, not a prose essay in comments. Repeatable logic living in SKILL.md prose belongs here; long explanations belong in `references/`. |
| `assets/*` diagrams (`*.mmd`, etc.) | Depicts one system or relationship. Flag a diagram fusing unrelated domains into a single chart. | Illustrates — does not re-encode a table already in SKILL.md, nor vice versa. |

Severity: flag one mixed-concern resource as **Should fix**, naming the concerns and the
proposed split. Flag a resource whose own opening advertises ≥2 topics, or that fuses ≥3
concerns, as **Must fix**. Propose one file/script/diagram per concern.

## Workflow shape (graphy-ness)

Judge whether the skill body has become multi-agent orchestration that belongs in a workflow
rather than a skill. Count these signals:

| Signal | What it looks like |
|---|---|
| Fan-out | Dispatches ≥3 mutually independent agents that could run concurrently |
| Parallel analysis axes | Multiple independent analysis axes run sequentially inside one agent brief |
| Deterministic control flow in prose | "for each…", numbered loops, "step 1 then 2 then 3, always" — orchestration described in words |
| Find → verify → synthesize | A discovery pass whose results are then independently checked and merged |
| Loop-until-dry / accumulate | Repeat until nothing new, or until a target count is reached |
| Leans on fan-out helpers | Body already invokes `parallel-agents`, `for-each`, or hand-rolled `Agent` fan-out |
| Sequential gate chain | A numbered step sequence of ≥ 3 steps where the agent acts as sole orchestrator between steps, re-loading full context at each. **First, check abort semantics.** A **sequential-halt chain** (each step either passes or the entire sequence aborts — e.g. a pre-flight gate sequence) does NOT qualify as a promotion candidate: steps are not independently executable and promotion adds no value over a script. For a halt chain: if all steps are pure mechanism, disposition is **script-extract**; if any step requires LLM judgment, disposition is **keep as a skill** (halt logic and judgment must co-locate). A **non-halt chain** (each step produces an independent result; failure of one does not abort others) does qualify. For a non-halt chain: if all steps are pure mechanism, disposition is **script-extract** — already covered by `SCRIPTABILITY_RUN`; if any step requires LLM judgment, disposition is **workflow-promote** — mechanism steps become script-calling subagents, judgment steps become reasoning subagents. |

This is distinct from the body-content repeatable-process check: repeatable-process is
deterministic *single-threaded* mechanics (grep/git/jq) that belong in a **script**;
graphy-ness is *multi-agent orchestration* that belongs in a **workflow**.

Severity: 2+ signals → **Should fix** — "Candidate for promotion to a workflow; invoke
`workflow-promote`." A **non-halt** sequential gate chain alone (≥ 3 steps) counts as 2
signals — the per-step context reload cost is high enough to make it a Should fix without a
second corroborating signal. A **sequential-halt/abort chain** does not count as a signal
toward this rule regardless of length. 1 signal → **Informational** with the same
recommendation. Promotion is a judgment-and-cost tradeoff against the four quality dimensions
(especially token efficiency vs. usability of a dedicated workflow), never a **Must fix** — a
frequently-run, cheap check may be better left a skill.

### Agent-task determinism (LLM-as-script anti-pattern)

A fourth signal type distinct from fan-out, loop-language, and fan-out helpers. For each
Agent/Workflow dispatch in the skill body, classify the task description:

| Label | Condition |
|---|---|
| DETERMINISTIC → flag | Task has deterministic-task patterns AND no judgment keywords |
| JUDGMENT → keep | Task contains weigh / assess / decide / interpret / evaluate / determine which |

**Unit-test discriminator:** "If you can write a passing unit test for the return value given
fixed inputs, the task is deterministic — write a script instead."

The signal `AGENT_DETERMINISM_HINTS` counts body lines that match deterministic patterns
without offsetting judgment language. Confirm each hit against the actual dispatch text.

Severity: 1 deterministic dispatch → **Informational**; 2+ → **Should fix**.

## Complexity (scriptability + decomposition)

The Complexity **rule** covers decomposition cues (section/branch/resource counts above) and
**scriptability** — the exact mirror of graphy-ness: where graphy-ness flags *multi-agent
orchestration* that belongs in a **workflow**, scriptability flags a *deterministic
single-threaded mechanism run* that belongs in a **script**. The `SCRIPTABILITY_RUN` signal
counts the longest contiguous run of numbered step-sections that are raw pure mechanism (a
`step1→step2→step3` flow of fixed CLI/git that the agent re-executes one command at a time),
after subtracting the three disqualifiers:

| # | Disqualifier | Why the section stays prose |
|---|---|---|
| 1 | **MCP-tool step** — `BuildProject`, `RunAllTests`, `XcodeRefresh…` | Bash cannot invoke MCP tools |
| 2 | **Interleaved judgment** — weigh / interpret / decide / assess | Judgment is the agent's job, not the script's |
| 3 | **User-consent gate** — pause / confirm / ask the user | Consent must stay an agent decision |

A step already collapsed to a lone `scripts/*.sh` invocation, or a state-mutating VCS/remote
action (`git commit|push|tag|merge`, `gh pr merge|create`), is not a raw mechanism run — the
signal excludes both, so an already-extracted skill reports `SCRIPTABILITY_RUN=0`.

Severity: `SCRIPTABILITY_RUN ≥ 2` → **Should fix** — "Steps N–M are a repeatable process;
extract to `scripts/` (run `/script-extract`)." A run of 1 is **Informational** with the same
recommendation. Like promotion, extraction is a judgment call, never a **Must fix** — confirm
the run against the skill text (the signal is heuristic) before flagging.

**`PROSE_BRANCH_COUNT` gate.** When `PROSE_BRANCH_COUNT ≥ 8`, inspect the branch language in
the body — two cases:

- **Conditional gate-selection** (e.g. `if file is .sh → shellcheck; if .md → markdownlint`) —
  a routing table the agent re-derives identically every invocation. Severity: **Should fix** —
  "N branch points form a routing table; extract to a script (`/script-extract`)."
- **Contextual reasoning** (e.g. `if the user intends X / depending on what the agent observes`)
  — judgment the agent must supply. Severity: **Informational** — report count as a decomposition
  cue alongside the other signals.

Threshold rationale: `git-commit/SKILL.md` (`PROSE_BRANCH_COUNT=14`) is the prototypical
false-negative that motivated this rule. A threshold of 8 catches clear routing-table cases
without firing on well-reasoned skills with 4–6 conditional clauses. Like all complexity
findings, never a **Must fix**.

## Verification-trigger reliability

Scoped **only** to a skill that *contains* an embedded verification step (a check meant to run
as a fixed part of the skill's flow — see `coding-standards` →
`references/context/02-VerificationLoops.md` §19.4, the Embedded pattern). A skill with no embedded
check is out of this finding's scope entirely — do not flag its absence.

For an in-scope skill, check two conditions:

| Condition | What to confirm |
|---|---|
| Reachability | The skill's step-flow reaches the check on the normal path, not only on a branch that rarely or never runs. |
| Surfacing | The skill's `description:` and body make the check visible, so it is pulled in when the skill runs. |

The paper's headline anti-pattern is an embedded check present in the prose but unreachable — it
reads as coverage the workflow does not have. Flag a failure of either condition as **Should
fix**, naming the unreachable or unsurfaced step and the fix. This is advisory, mirroring the
other complexity signals (graphy-ness → `workflow-promote`, scriptability → `script-extract`,
interface-over-examples) — reported in the verdict, never a **Must fix** or a new blocking gate.

## Verdict and recommendation table

End with a verdict (Ready / Needs fixes / Needs redesign) and a recommendation table:

| Priority | Item | Location |
|---|---|---|
| **Must fix** | *description* | Frontmatter / Line ~N |
| **Should fix** | *description* | Section / Line ~N |
| **Informational** | *description* | Section |

If the table is entirely empty, write: "No findings — skill conforms to all requirements."
