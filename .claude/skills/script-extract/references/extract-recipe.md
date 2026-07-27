# Extract Recipe — Skill Prose to Script Invocation

The skill-side half of extraction. This is the **dual** of `workflow-promote`'s
`wrap-recipe.md`: where that recipe moves multi-agent orchestration into a `.js` workflow,
this recipe moves a deterministic run of mechanism into a `.sh` script and trims the skill
body to invoke it.

---

## The core scriptability signal

A run of skill-prose steps is a scriptability candidate when it is a maximal **contiguous**
sequence of pure mechanism:

- **Deterministic CLI/git** — `markdownlint-cli2`, `vale`, `git`, `gh`, `shellcheck`, and the
  like, invoked with fixed arguments that produce the same result every run.
- **Deterministic branching** — `if exit-code`, `if file exists`, string-parse-then-derive,
  and other decisions computable from inputs with no interpretation.

This is the exact mirror of `workflow-promote`'s graphy-ness signal (agent-dispatch +
loop-language + fan-out helpers → "promote to workflow"). Here the signal is
"contiguous pure-mechanism run → extract to `scripts/`".

## The three disqualifiers — subtract before recommending

A run is extractable only to the extent it is free of all three. Each disqualifier trims the
run at its boundary; the deterministic remainder is what moves to the script.

| # | Disqualifier | Why it stays in the skill | What still extracts |
|---|---|---|---|
| 1 | **MCP-tool steps** — `BuildProject`, `RunAllTests`, `XcodeRefreshCodeIssuesInFile` | Bash cannot invoke MCP tools | The CLI-runnable steps around them |
| 2 | **Interleaved judgment** — weigh / interpret / decide | Judgment is the agent's job, not the script's | The script becomes the deterministic *gate around* the judgment |
| 3 | **User-consent gates** — pause-for-confirmation (e.g. `git-push` main-branch guard) | Consent must stay an agent decision | The *derivation* feeding the gate (script emits a verdict; skill acts on it) |

When a disqualifier sits *inside* a run, the run splits: the deterministic segments extract,
the disqualifying step stays as prose, and the script is invoked on each side of it.

## The CLI-first decision order

Per `CLAUDE.md`'s repeatable-process principle:

1. **Existing brew CLI** — if one installed tool covers the whole run, invoke it directly; no
   new script.
2. **Otherwise write a script** — `scripts/<name>.sh` when a single skill consumes it;
   `.claude/scripts/<name>.sh` when two or more skills share it.

## What is kept versus replaced

| Skill element | Fate |
|---|---|
| Frontmatter `description` (SDO trigger) | **Keep** unchanged — it is why the skill stays discoverable |
| `references/` files | **Keep** — the script does not carry prose knowledge |
| Judgment steps | **Keep** in the skill — the script gates around them |
| User-consent gates | **Keep** in the skill — consent is an agent decision |
| MCP-tool steps | **Keep** as prose — bash cannot invoke them |
| The deterministic mechanism run | **Replace** with a single script invocation |
| Post-run reporting | **Keep** — driven by the script's exit code / emitted verdict |

## Script authoring requirements

Every extracted script must:

- Start with `set -euo pipefail` within the first 5 lines.
- Derive `REPO=$(git rev-parse --show-toplevel)` rather than hardcoding a path.
- Send all error/warning messages to stderr (`>&2`).
- **Preserve the exact exit-code semantics** the inline prose had — behavior-preserving
  extraction moves mechanism, never changes it.
- Be report-only (emit a verdict, no side effects beyond its documented mechanism) when it
  wraps a consent or judgment gate.
- Ship with a test under the skill's `tests/` in the same commit.

## Before and after

**Before** — the skill body is a multi-step mechanism run: "run markdownlint `--fix` on
staged markdown, re-stage the repaired files, run vale with the vendored styles, fail on lint
errors." Deterministic prose the main agent executes one command at a time, re-derived on
every invocation.

**After** — that run is a `scripts/<name>.sh` script, and the skill body is a single
invocation plus a one-line description of the gate. The mechanism lives in one tested,
shellcheck-clean place; the skill keeps only discovery and the decision to run the gate.

## Worked example — `git-commit` Steps 8–9

The canonical before/after for this recipe, extracted in Plan 2.16 Phase 2 — the
determinism mirror of `wrap-recipe.md`'s `plan-implement` reference pair.

**Before.** `git-commit` SKILL.md carried two inline bash blocks. Step 8 ran
`markdownlint-cli2 --fix` on the staged markdown set, `git add`-ed the repaired files, then
re-ran `markdownlint-cli2` (must exit 0 — remaining violations block). Step 9 ran
`vale --output=JSON`, counted `error`-level findings with `jq`, and blocked (exit 1) on any.
Both blocks re-derived the staged-markdown set, and both degraded to a Should-fix advisory
when a tool was missing. The main agent executed this pure-mechanism run one command at a
time on every commit — a live repeatable-process violation.

Applying the recipe: no single brew CLI covers markdownlint-fix + re-stage + vale together
(CLI-first decision order → write a script). No disqualifier is present — no MCP tool, no
interleaved judgment, no consent gate — so the whole Steps 8–9 run extracts.

**After.** The run is one script, `git-commit/scripts/markdown-gate.sh`, with the exact
exit-code semantics preserved (fail-closed on unfixable markdownlint, block on any
vale error-level finding, Should-fix advisory when a tool is absent). `git-commit` SKILL.md
Steps 8–9 collapse to a single invocation plus a one-line description of the gate:

```bash
bash "$(git rev-parse --show-toplevel)/.claude/skills/git-commit/scripts/markdown-gate.sh"
```

With no arguments the script gates the staged ACM markdown set; a file-list argument gates
an explicit set (used by the test under `git-commit/tests/`). The mechanism now lives in one
tested, shellcheck-clean place; the skill keeps only discovery and the decision to run the
gate.
