---
name: plan-create
description: This skill should be used when the user asks to create or draft a new PlanN.md for this project.
---

# Plan Create

## Invocation

```text
/plan-create "<plan title>" "<one-line description>" [--release major|minor|patch] [--allow-dewey]
```

- `"<plan title>"` — the plan's **title**. New plans are minted as a **date-slug**
  label `YYYY-MM-DD-<kebab-title>` (Plan 3.8, D1), e.g. `2026-07-27-affine-traversal`,
  stored as `plans/<slug>.md`. The date is the creation date (`date -u +%F`); the kebab
  comes from the title. On a genuine same-day + same-title clash the generator appends
  `-2`, `-3`, … (D5). The label is deliberately **not** a version: concrete semver
  versions are computed at land time from the declared release kind (Plan 3.2, D1/D4).
  - **Dewey (deprecated) — blocked for new plans:** Plan 3.8 (D6) was the
    Dewey→date-slug boundary, so a Dewey-decimal id (`3`, `2.2`, `4a`) supplied for
    a **new** plan is now **rejected** by `parse-args.sh` (exit 2), steering the
    author to a date-slug (Plan `2026-07-29-plan-dag-hardening-self-triage`, Phase 6,
    D4). The rare legitimate case — resurrecting an in-flight historical Dewey plan —
    uses the `--allow-dewey` escape hatch. This guard fires at **authoring only**; the
    dual-form **resolvers are untouched**, so historical Dewey labels (e.g. the
    immutable `plan: Plan3.8` tag trailer) still resolve everywhere (Plan 3.8, D3).
  - Phases within a plan remain Dewey-decimal (`1`, `1.2`, `2`, …); a phase `1.2` is an
    interpolated step added when a phase needs splitting after the plan was written.
- `"<one-line description>"` — user's initial intent; seeds the Overview and title, but the interview may refine it.
- `--release major|minor|patch` — the plan's release kind (default `patch`). This is the authoritative bump magnitude the land-time tagger applies; it is written into the plan header (Step 4). INDEX is **not** updated at create time (filled post-merge only). Prefer `patch` for tooling-only plans; use `minor`/`major` only when the library surface or product story warrants it.

Parse arguments by running:

```bash
REPO=$(git rev-parse --show-toplevel)
bash "$REPO/.claude/skills/plan-create/scripts/parse-args.sh" "<plan title>" ["description"] [--release <kind>]
# outputs: PLAN=<date-slug>  PLAN_DIR=plans  FILE=plans/<slug>.md  RELEASE=<kind>  DESCRIPTION=...
```

If the title or description is missing, ask for it **via User-question UX** (one question,
options + Recommended + Other + Back — see Step 2) before running the script. If `--release`
is omitted, settle the kind in the interview (one option-based question; default Recommended =
`patch`).

---

## Step 1 — Dispatch the Project Scout

Dispatch a Project Scout agent before reading any project documents yourself. The scout reads the full reference corpus and returns a compact project state summary. Use the summary exclusively during the interview — do not accumulate the raw reference documents in your own context.

Project Scout agent prompt:

> You are a Project Scout. Read the project's reference documents and return a compact project state summary. Do not edit any files.
>
> Plan being created: Plan [N] — "[DESCRIPTION]"
>
> If `.claude/PROJECT.md` exists, read it first — it lists the reference documents and their reading order. If it does not exist, read in order: `Vision.md`, `README.md`, `CHANGELOG.md`, and the highest-numbered `PlanN.md` file present.
>
> Run `bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh" --kind bug` (the kind-scoped, ref-based bug view — a plan item never appears in it, D6; `git bug ls`'s bleve index is stale on git-bug 0.10.1 and is never used for a listing) and note any open issues. Read each reference document fully. Return this structured summary and nothing else:
>
> ```text
> PROJECT_PURPOSE: <one paragraph from the purpose statement>
>
> REFERENCE_DOCS:
> <list of reference documents found, with their paths>
>
> NAMING_CONVENTIONS:
> <bullet list — type naming rules, reserved operators, operator spelling constraints>
>
> HARD_CONSTRAINTS:
> <bullet list — from Evolution.md or equivalents: prohibited constructs, migration rules>
>
> LAST_PLAN_DELIVERED:
> <plan number and version, one sentence per major deliverable>
>
> CURRENT_API_SURFACE:
> <bullet list of current public types, protocols, and operators>
>
> OPEN_QUESTIONS:
> <unresolved questions from the last plan's Open Questions section, or "none">
>
> SKILL_INVENTORY:
> <bullet list of skills in .claude/skills/ relevant to this project domain>
>
> OPEN_BUGS:
> <list of open git-bug IDs and titles from `plan-bug-enumerate.sh --kind bug`, or "none">
>
> PLAN_FILE_PATH: Plan[N].md
> VERSION_TARGET: <derived from plan numbering rules>
> MISSING: <"PROJECT.md absent" if not found; otherwise "none">
> ```

After the scout returns, proceed to Step 2 using the summary. Do not read any reference document yourself. (This implements the Scout pattern — see the `scout` skill for the canonical template and brief field design rules.)

**Fallback:** If the scout reports `MISSING: PROJECT.md absent`, tell the user that `.claude/PROJECT.md` is absent and should be created after this plan is complete. Proceed with the interview using the summary the scout was able to build.

---

## Step 2 — Interview (User-question UX — HARD)

After the scout returns, interview the user **before writing a single line of the plan**.

**HARD — follow User-question UX for every pause** (`coding-standards` →
`references/context/03-UserQuestionUX.md`):

| Rule | Requirement |
|---|---|
| One at a time | **One decision per turn** — never batch free-form multi-question groups |
| Options | Always present **labelled options** (not an open multi-paragraph prompt) |
| Recommended | Mark **≥1 option as `(Recommended)`** (preferred first when possible) |
| Other | Always include **`Other`** (free-form) |
| Navigation | Include **`← Back`** (previous question) and **`Cancel interview`** on multi-step steps |
| Harness | Claude Code → `AskUserQuestion`; CLI/Grok → same option list in chat; Xcode/GUI → host picker if available, else same list |

**Forbidden:** presenting Group A–G as bullet free-form questionnaires in one message.

### Question bank (ask sequentially)

Walk the bank **one question at a time**. After each answer: one-line capture confirm, then the
next. Skip questions already settled by invocation flags (e.g. `--release`) or by prior answers
that make them N/A. For each question, invent concrete options from the scout summary; always
add Recommended + Other + Back/Cancel.

**Scope**

1. Primary deliverable (type / protocol / tooling surface / skill suite).
2. Explicit deferrals (what is **out** of this plan).
3. Minimum useful after Phase 1 only.
4. Replaces/removes existing APIs or standing rules? (Recommended: none.)
5. Open bugs from scout — incorporate / none? (Recommended: none unless clearly related.)

**Architecture**

1. Key design tradeoff to lock (options from scout HARD_CONSTRAINTS / design docs).
2. Naming / operator reservations to lock in Phase 1? (Recommended: none / follow existing.)
3. `Package.swift` dependency changes? (Recommended: **No** — any Yes requires explicit approval.)
4. Release kind: `patch` **(Recommended)** / `minor` / `major` / Other. (Skip if `--release` set.)

**Phase structure**

 1. Rough phase count (e.g. small 3–4 / medium 5–7 **(Recommended for most)** / large 8+ / Other).
 2. Natural ordering constraint (pick among scout-suggested orderings / Other).
 3. Phase 0 housekeeping needed? (Recommended: **No** unless dirty tree / tag repair.)

**Correctness** (Swift-heavy plans; for pure tooling, offer N/A as Recommended)

 1. Primary correctness property / verification skill (law-verify / tests / script-review / N/A).
 2. Prefer rich code-based acceptance refs where possible? (Recommended: **Yes** — Plan 3.4 D4.)

**Docs & skills**

 1. Which reference docs need updates after land? (PROJECT / CLAUDE / skills / none / Other.)
 2. New skills this plan creates? (none **(Recommended)** / name via Other / list options from scout.)

**Migration**

 1. New prohibited constructs or renames? (Recommended: **None**.)

**Non-goals & risks**

 1. Top non-goal (options from scout LAST_PLAN / design deferrals / Other).
 2. Unchanged behaviors / regression contract (byte-identical Swift API **(Recommended for tooling)** / Other).
 3. Top risk + mitigation pair (options from scout / Other).

> Release kind is settled at Q9 (versioning), not by phase structure. Commit & Tag records the
> kind; concrete semver is assigned at land.

---

## Step 3 — Synthesize and confirm

Summarize what you heard (structured bullets):

- Plan title and release kind (not a hard-coded version)
- Key deliverables and explicit non-goals
- Proposed phase list (one line each, Dewey-decimal numbered)
- Architectural decisions to record in the Decision Log
- Unchanged behaviors (regression contract)
- Top risks and mitigations
- Any open questions that remain unresolved

Present confirmation via **User-question UX** (one question):

- **Accept summary and write the plan (Recommended)**
- **Edit one section** (then ask which section — options + Other)
- **← Back to last interview question**
- **Cancel — do not write a plan**
- **Other**

Do **not** write the plan until Accept (or Other that clearly accepts).

---

## Step 4 — Write the plan

Load `references/plan-template.md` for the canonical plan structure. Load `references/phase-gate.md` for the required phase-gate checklist content.

Use the template path from `.claude/PROJECT.md` (Skill Configuration → `plan-create`).

Write the plan to the `FILE` path from `parse-args.sh` (`plans/<slug>.md` for a date-slug
label, or `plans/Plan<N>.md` for a deprecated Dewey label — the value already includes the
`plans/` prefix).

Fill every placeholder from the interview answers — **no `<!-- placeholder -->`-style comments may remain**. All four sections must be populated:

- **Non-Goals** — scope exclusions
- **Unchanged Behaviors** — regression contract
- **Risks & Mitigations** — top risks with recovery paths
- **Decision Log** — at minimum D1, with the table row AND a prose subsection

Write the plan's **release kind** into the header as a single greppable line — this is the
canonical, authoritative source of the bump magnitude the land-time tagger reads (Plan 3.2, D2):

```markdown
> **Release:** <RELEASE>
> **Landed:** _assigned at land_
```

Use the `RELEASE` value from `parse-args.sh` (or the interview's Group B answer). The `Landed:`
line is a placeholder the land-time tagger fills with the concrete version at land (Plan 3.8,
D2) — do **not** hard-code a `0.N.0` version, which is no longer derived from the plan label.

Every phase must include:

- **Goal** — one sentence
- **Interfaces** — Consumes / Produces (exact type/protocol/operator names)
- **Prerequisites** — prior phase checklist all `[x]`
- **Steps** — numbered, with canonical Swift code examples where known
- **Checklist** — ending with fast diagnostics, full build, format, lint, and code-review items

When a phase's acceptance criterion is a testable property, cite the executable artifact that
checks it via the checklist's optional **"Verified by"** line (naming the `law-verify` case,
snapshot suite, or `Vision.md` example function) rather than restating the property in prose —
the rich-reference convention (advisory, Plan 3.4 D4; `coding-standards` →
`references/context/01-ContextEngineering.md` §18.5). Prose stays valid where no executable form fits.

The second-to-last phase is always **Exports, Docs, CHANGELOG** and the last is always **Commit & Tag** (the version tag is computed at land from the declared release kind, not derived from the plan number).

Any open questions from Step 3 go into an **Open Questions** section at the end — not dropped silently.

---

## Step 5 — Hard-import into git-bug store (mandatory)

**Date-slug new plans only** (plan-create already rejects Dewey without `--allow-dewey`).
After Step 4 writes `plans/<slug>.md`, the plan **must** enter the git-bug store before create
reports success (Plan `2026-08-02-hard-gate-new-plans-into-git-bug-store`, D1/D3). Do **not**
treat plan-bug create as optional prose under the INDEX/commit step.

From the repo root, run the shared scripts only (no skill-local import/assert helper):

```bash
REPO=$(git rev-parse --show-toplevel)
# FILE is plans/<slug>.md from parse-args.sh; PLAN is the date-slug label
/opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-import.sh" import --file "$FILE"
/opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-assert-gitbug.sh" "$PLAN"
```

| Assert exit | Meaning | Action |
|---|---|---|
| **0** | `SOURCE=gitbug` + non-empty `PLAN_BUG_ID` | Create may report success; continue to Step 6 |
| **1** | Malformed label / resolve failure | **HALT** — fix label or environment; do not claim create complete |
| **2** | `SOURCE=file` or empty `PLAN_BUG_ID` | **HALT** — retry import; check store lock / git-bug; do not claim create complete |
| other non-zero | Unexpected failure | **HALT** |

Import is **idempotent** (safe if re-run). Do **not** pass `--allow-file` to assert — production
create is fail-closed.

**Abandoned-draft recovery (brief):** create-time import can leave open `kind:plan` bugs for
never-reviewed drafts. Close the plan-bug when abandoning, or leave it open with a short note;
do not delete store history by hand. Full recovery text lives in `.claude/PROJECT.md` (Phase 5
of the hard-gate plan).

Dewey/`--allow-dewey` resurrection paths keep the reversible `SOURCE=file` fallback — skip this
hard-import gate for those intentional legacy labels only.

---

## Step 6 — Do **not** register in plans/INDEX.md

Feature branches never stage `plans/INDEX.md` (Plan `2026-07-30-index-master-only-land-fill`,
D1/D8; bugs `40837a2` / `cf0d897`). After Step 5 hard-import succeeds:

- Commit the plan file only — **no** `plan-index.sh add`. Hard-import already ran in Step 5;
  do not re-state optional “plan-bug create” here.
- INDEX gains the row **post-merge** via the land-path index-fill + correction PR (not on this
  branch). In-flight PRs that already touch INDEX are fine; new work does not.

The plan file header written in Step 4 remains the authority for the release kind.

---

## Step 7 — After writing

Tell the user to run `/plan-review` against the new plan file before starting Phase 1. Do not begin implementation.
