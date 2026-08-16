---
name: script-extract
description: This skill should be used when a skill's prose contains a deterministic step-flow that should move into a script, when skill-review flags a scriptability finding, or when asked to extract mechanism out of a skill body into scripts/.
allowed-tools: [Read, Write, Edit, Bash, Skill]
metadata:
  tier: core
  pack: core
  invocation: discovered
---

# script-extract

Extract a deterministic run of skill-prose steps into a script, then trim the skill body to
invoke it — the **dual** of `meta:workflow-promote`. Where `meta:workflow-promote` moves multi-agent
*orchestration* out of a skill into a `.js` workflow, `script-extract` moves a
`step1→step2→step3` run of pure *mechanism* out of a skill into a `.sh` script, per the
repeatable-process principle in `CLAUDE.md` (AI handles judgment; scripts handle repetition).

Extraction is triggered directly, or by `/meta:skill-review`'s scriptability finding.

## Confirm the candidate

Extract only a genuinely deterministic run — a maximal contiguous sequence of steps that are
pure mechanism: deterministic CLI/git commands plus deterministic branching, with the same
result on every invocation. The judgment is `/meta:skill-review`'s (its scriptability check);
re-confirm here before transforming.

Subtract the **three disqualifiers** before recommending — a run is *not* extractable to the
extent it contains any of them:

1. **MCP-tool steps** (`BuildProject`, `RunAllTests`, `XcodeRefreshCodeIssuesInFile`, …) —
   bash cannot invoke MCP tools; these stay as skill prose.
2. **Interleaved judgment** — a step requiring the agent to weigh, interpret, or decide.
   The script becomes the deterministic *gate around* the judgment, never a replacement for it.
3. **User-consent gates** — a step that pauses for confirmation (e.g. a `vcs:git-push`
   main-branch guard). Consent stays in the skill; only the derivation feeding it is extracted.

A single-step skill, a judgment/conversation skill, or a skill whose value is its prose
knowledge is **not** a candidate — leave it a skill. See `references/extract-recipe.md` for
the full signal-minus-disqualifiers model.

Run the advisory decision-signal detector and quote its output in the assessment:

```bash
harness exec decision-signals.sh <skill-name>
```

The detector scans for the five decision signals of
`standards:coding-standards` → `references/workflow/01-WorkflowRouteDiscipline.md` §17.2 (durable state across
steps, explicit-branch dependence, repair-route-on-failure, human-review gate, audit-trail
need) and prints a `RECOMMENDATION` of `promote` / `extract` / `keep`. It is **advisory,
never blocking** (D3): weigh it, do not obey it. An `extract` recommendation (signals present
with no agent fan-out) corroborates a script candidate; a `promote` recommendation points at
`/meta:workflow-promote` instead; a `keep` recommendation is a strong cue to leave the skill as
prose.

## Extract procedure

1. **Identify the extraction unit** — the maximal contiguous run of pure-mechanism steps,
   with the three disqualifiers subtracted at its boundaries.
2. **Apply the CLI-first decision order** — reuse an existing brew-installable CLI if one
   covers the whole run; otherwise write `scripts/<name>.sh` (skill-local) or
   `.claude/scripts/<name>.sh` (when two or more skills consume it).
3. **Author the script** — `set -euo pipefail`, errors to stderr, preserve the exact exit-code
   semantics the prose had. A script wrapping a consent/judgment gate is report-only (emits a
   verdict; the skill acts on it). **Resolve paths by role (portability, Bucket 2):** locate the
   script's *own* peer scripts/resources with `BASH_SOURCE`
   (`SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"`), **never** by reconstructing
   a `.claude/skills…` path from the git toplevel. Reach *another* pack's script through
   `harness exec <script>`; reach the repo as the script's *subject* through
   `${CLAUDE_PROJECT_DIR}` (Bucket 5). `${CLAUDE_SKILL_DIR}` is a
   markdown-only substitution — never write it inside a `.sh`. See `standards:coding-standards` →
   `references/bash/01-ScriptDevelopment.md` (Bucket 2) and `skill-creator/references/resource-resolution.md`.
4. **Trim the skill body** to a single invocation of the script plus a one-line description of
   what the gate does. Keep the frontmatter `description` and every `references/` file unchanged.
5. **Add a test** under the skill's `tests/` exercising the script on a representative fixture.
6. **Hand off to `/core:script-review`** — it runs shellcheck, shfmt, structural checks, and the
   tests as the designated review gate for the extracted script.

The script owns the mechanism; the skill owns discovery, the judgment, and any consent gate.
Never delete the skill — that would forfeit SDO discoverability.

## When NOT to use (mandatory output section)

Every extraction assessment must end with a **When NOT to use** section (rec #6,
`references/workflow/01-WorkflowRouteDiscipline.md` §17.6). Name the simpler alternative the extraction
beats and the case where the simpler form is better:

- **Simpler alternative:** leaving the run as skill prose (or an inline CLI call).
- **When the simpler form wins:** the step needs judgment, runs once, or has no repeated
  deterministic core — then prose is simpler and correct. Extract only when a step must
  execute identically on every invocation. State this explicitly; a `keep` recommendation
  from the decision-signal detector belongs here.

## References

- `references/extract-recipe.md` — the core scriptability signal, the three disqualifiers, the
  CLI-first decision order, and the skill-side before/after transform, with `vcs:git-commit`
  Steps 8–9 as the worked example.

---

`assets/graph.mmd` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.
