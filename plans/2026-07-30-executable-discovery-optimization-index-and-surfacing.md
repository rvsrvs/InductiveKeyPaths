# Executable Discovery-Optimization index & surfacing

> **Release:** patch
> **Landed:** 0.3.18

---

## Overview

Skill Discovery Optimization works because every skill carries a WHEN-only `description:`, the
harness auto-surfaces all skill descriptions each session, and `skill-creator`/`skill-review`
optimize them. **Scripts and workflows have none of that** — no indexed description convention, no
catalog, and nothing that surfaces them — so I re-author ad-hoc `.sh` one-liners and re-run
already-approved scripts under trivially-varied command text, triggering fresh permission prompts
each time. I cannot prefer what I cannot see.

This plan delivers the **demand side** of the design's two-sided optimization (design spec
`docs/specs/2026-07-29-session-script-mining-design.md`): a **Discovery-Optimization surface** that
makes approved executables discoverable. It supplies the three things skills already have —

1. a standard **executable header convention** (`# when:` / `# usage:` / `# approved:`) that is the
   script analog of a skill `description:`; workflows reuse their existing `meta`;
2. a generator (`build-executable-index.sh`) that harvests those headers + workflow `meta` into a
   unified, approved-first `.claude/scripts/INDEX.md`; and
3. **session surfacing** (a CLAUDE.md pointer + prefer-approved authoring rule, plus a best-effort
   SessionStart hook) so the index is visible before I author anything;

and it hardens `script-review` (and `workflow-review`) with a **discoverability (SDO) dimension** so
new executables are born discoverable.

The **supply side** — landing-time mining of ad-hoc scripts/workflows, the git-bug `do/*` backlog,
`script-extract` session-mode, and the recurring promotion plan — is deliberately **deferred to a
follow-up plan** (D1). That side hinges on an unproven assumption (that a bash sweep can locate and
parse session transcripts at landing time), so the demand side lands first: it delivers standalone
value (discoverability) and de-risks the whole program.

This is a **tooling/meta plan**: it touches only `.claude/` scripts, hooks, skills, markdown, and
`.claude/settings.json` — **no Swift library sources, no `Package.swift`**.

### Delivered vs. deferred

| | Current (`0.3.13`) state | This plan's end state |
|---|---|---|
| Script discoverability | None — scripts found only by file-listing; no catalog, no WHEN summary | Unified `INDEX.md` lists every shared `.sh` + every workflow with a WHEN summary, kind, path, approval; approved-first |
| Header convention | Ad-hoc free-text comments (`# name.sh — purpose`) | Standard `# when:` / `# usage:` / `# approved:` block; generator **fails** on a headerless shared script |
| Session surfacing | Skills + `MEMORY.md` auto-surface; scripts/workflows do not | CLAUDE.md pointer + prefer-approved rule (baseline) + best-effort SessionStart hook loading `INDEX.md` |
| `script-review` SDO | Structural/lint/test checks only; no discoverability check | New discoverability dimension: header present + crisp WHEN triggers (headerless = Must-fix) |
| `workflow-review` SDO | `meta.name`/`meta.description` **presence** check only | Adds a `meta`/`whenToUse` **quality** dimension (mirror of `skill-review` SDO) |
| Landing-time mining (supply side) | N/A | **Deferred to a follow-up plan** (D1) — not delivered here |

### Unchanged behaviors

Explicit regression contract — these must behave identically after this plan:

- **prose-mode `script-extract`** is untouched — no change to its front-end or the shared
  write→route→`script-review` tail.
- **Every existing script behaves identically** — the new header is inert comment lines; adding it
  changes no runtime behavior, exit code, or output.
- **No Swift or `Package.swift` changes.**
- The hard rules hold unchanged: never-push-`master`, worktree branch/path discipline, the bash-5
  shebang rule, the `node --check` workflow gate, and the git-bug store `flock`.
- Existing hooks — `block-raw-build.sh`, `block-master-push.sh`, the `settings.json` absolute-path
  guard, and the `settings.local.json` swiftformat hook — keep their current behavior; the new
  SessionStart hook is purely **additive**.

---

## Non-Goals

Deferred to the follow-up **supply-side** plan (fenced here to pre-empt scope drift):

- **All landing-time mining** — session-transcript review, filesystem sweep for orphaned `.sh`, and
  discovery-miss tagging against `INDEX.md`.
- **Landing-time DO re-audit** of a plan's landed delta.
- The git-bug **`do/*` bug family** (`do/candidate`, `do/review`, `do/{script,workflow,skill}`,
  `do/discovery-miss`) and any `flock`-guarded candidate writes.
- **`script-extract` session-mode** front-end.
- The **recurring promotion-plan template** and any dogfood promotion pass.
- The **transcript-access feasibility spike** — it becomes **Phase 1 of the follow-up plan**, not
  this one (per the design's "sole detector" assumption, which must be proven before the sweep is
  built).

Out of scope entirely:

- A `find-script` CLI (design-rejected in favour of a surfaced `INDEX.md` + prose rule; revisit only
  if the habit does not take).
- Adding the header convention or the index to **skill-local** `.claude/skills/*/scripts/*.sh` as
  index entries — those are discovered via their owning skill (D2). The header convention and the
  `script-review` SDO dimension still _apply_ to them; they are simply not indexed.
- Auto-rewriting historical skills/scripts to reference the new INDEX.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| The harness does not honour a `SessionStart` hook (not a hook type in use today) → the index is not auto-surfaced | Med | The **CLAUDE.md pointer + prefer-approved rule is the authoritative baseline** (D3); if the hook does not fire, surfacing degrades to the pointer, which mirrors how reference docs already load. Phase 3 verifies whether the hook fires and documents the outcome either way. |
| Backfill (Phase 2) misses a script → the "fail on headerless" generator blocks the land | Med | The generator prints **all** offending scripts in one run (not fail-fast); a `bats` invariant asserts every shared script carries a header, so a miss is caught in Phase 2, not at land. |
| The `settings.json` absolute-path `PostToolUse` guard rejects the new hook registration | Low | Non-risk on inspection: the guard only examines `.permissions.allow[]` entries, **not** `hooks[].command` strings, so it never rejects a hook registration regardless of path form. The hook still uses **relative paths via `$CLAUDE_PROJECT_DIR`** as correct practice, mirroring `block-raw-build.sh`; Phase 3 confirms `settings.json` stays valid and the existing hooks are intact. |
| Non-deterministic INDEX ordering → noisy diffs, unstable review | Low | The generator sorts deterministically (approved-first, then path); a `bats` case asserts byte-stable output across two runs on the same corpus. |
| Scope creeps back into mining | Low | Non-Goals fence + D1; the plan ships no `do/*` labels, no sweep, no transcript access. |

---

## Global Constraints

Project-wide invariants every phase must respect (adapted for a tooling/meta plan):

- **No Swift or `Package.swift` changes** — `.claude/` scripts, hooks, skills, markdown, and
  `.claude/settings.json` only.
- **Claude/the bot must never push to `master` and never merge** — the maintainer merges; Claude's
  land path ends at a merge-ready PR and STOPs.
- All scripts start with the brew bash-5 shebang `#!/opt/homebrew/bin/bash`; never `mapfile` in a
  raw Bash-tool call; guard a non-empty list before any mutating expansion (CLAUDE.md hard rule).
- `.claude/settings.json` allow-rules and hook commands use **relative paths only** (a `PostToolUse`
  `Edit|Write` hook rejects absolute paths there).
- Mechanism belongs in scripts, judgment in agents (repeatable-process principle); routing/decision
  functions get `route-verify` fixtures.
- Changed scripts pass `shellcheck` + `shfmt -d` (`-i 4 -ci`, the repo convention) + their `bats`
  suite + `script-review`; changed skills pass `skill-review`; changed markdown passes
  `markdownlint` + `check-doc-links.sh`; changed workflows pass `node --check`.
- Zero-warnings discipline applies to lint gates: a `shellcheck`/`markdownlint` violation is a
  failure.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | Worktree preflight; confirm max tag `0.3.13`; commit only this plan's own files (leave concurrent-agent edits untouched) |
| 1 | Header convention + `build-executable-index.sh` | Locked `# when:`/`# usage:`/`# approved:` block; generator harvests `.sh` headers + workflow `meta` → `.claude/scripts/INDEX.md` (kind, WHEN summary, path, approval; approved-first; fails on a headerless shared script); `bats` + `route-verify` fixtures |
| 2 | Backfill + first INDEX | The header added to every shared `.claude/scripts/*.sh`; the seed `INDEX.md` generated; `bats` invariant that no shared script is headerless |
| 3 | Surfacing + prefer-approved rule | CLAUDE.md pointer + prefer-approved authoring rule; best-effort `SessionStart` hook loading `INDEX.md` (relative paths, guard-safe); Phase records whether the hook fires |
| 4 | Reviewer SDO dimensions | `script-review` header/WHEN discoverability dimension (headerless = Must-fix); `workflow-review` `meta`/`whenToUse` quality dimension |
| 5 | Docs, PROJECT.md, CHANGELOG | PROJECT.md mechanism/skill tables; CLAUDE.md pointer wired + stays a map; CHANGELOG; `/context-review` |
| 6 | Commit & Tag | Land-time-computed patch tag (≥ `0.3.14`) via the master-safe land |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Split scope — ship the DO **demand side** only; defer all mining | The design frames one bootstrap plan carrying both sides; the supply side hinges on unproven transcript access | (a) one mega-plan (all 7 deliverables); (b) one plan, demand-first phased; (c) split: demand-side plan now, supply-side follow-up | Split (c): this plan is the discovery surface; mining, `do/*` backlog, session-mode, and the promotion template become a follow-up whose Phase 1 is the transcript-access spike |
| D2 | Index scope = shared `.claude/scripts/*.sh` + `.claude/workflows/*.js` only | Skill-local scripts are already discovered via their owning skill's `description:` | (a) index everything incl. skill-local; (b) index only shared scripts + workflows | (b): the unified index covers shared scripts + workflows; the header convention and `script-review` SDO still _apply_ to skill-local scripts, they are simply not indexed |
| D3 | Surfacing = CLAUDE.md pointer (baseline) + `SessionStart` hook (best-effort) | `SessionStart` is not a configured hook type in this repo today; the pointer is a proven pattern | (a) hook only; (b) pointer only; (c) both | (c): the pointer + prefer-approved rule is authoritative and always works; the hook is additive auto-surfacing that degrades gracefully if the harness ignores it |
| D4 | Generator **fails** on a headerless shared script; backfill is a dedicated phase | A warn-only generator lets the corpus rot; a hard fail forces adoption but needs the existing corpus backfilled first | (a) warn-only; (b) fail + one-shot backfill phase + `bats` invariant | (b): the generator fails (listing all offenders), Phase 2 backfills the whole corpus, and a `bats` invariant keeps it green |
| D5 | Release kind = `patch` | Touches only `.claude/`, ships no library API; consistent with the 0.3.10–0.3.13 tooling patches | (a) minor; (b) patch | (b) patch → land-time-computed ≥ `0.3.14` |

### D1 — Split scope: demand side now, supply side deferred

The design is a two-sided optimization: a **demand side** (make approved executables discoverable)
and a **supply side** (mine ad-hoc scripts/workflows at landing and promote them). The supply side
rests on a single load-bearing, unproven assumption — that a bash sweep can locate and parse Claude
session transcripts at landing time ("landing-time session-log review is the sole detector"). If
that access is unavailable or unstable, the "sole detector" decision collapses and the design must
pivot. Rather than build the discovery surface _and_ the mining machinery on top of an unproven
prior in one land, this plan ships only the demand side — which delivers standalone value
(discoverability + fewer permission re-prompts) and is independent of transcript access. The supply
side becomes a follow-up plan whose **Phase 1 is a transcript-access feasibility spike** (prove
transcript location + a "since last sweep" marker, with a documented fallback to a filesystem-only
sweep) before any sweep is built.

### D2 — Index scope: shared scripts + workflows only

The unified `INDEX.md` catalogs `.claude/scripts/*.sh` (cross-cutting, shared) and
`.claude/workflows/*.js`. Skill-local scripts under `.claude/skills/*/scripts/` are **not** indexed:
they are private mechanism owned by a skill and are already discovered transitively through that
skill's auto-surfaced `description:`. Indexing them would duplicate skill discovery and bloat the
surface. The **header convention** and the **`script-review` SDO dimension** still apply to every
script, skill-local included — the convention is universal; only the _index_ is scoped to shared
executables.

### D3 — Surfacing: pointer baseline + best-effort hook

Skills and `MEMORY.md` are auto-surfaced by the harness; scripts/workflows are not, so the index
must be surfaced deliberately. `SessionStart` is not a hook type currently configured in this repo
(only `PreToolUse`/`PostToolUse` are), so relying on it alone is a risk. The plan therefore ships
**two** mechanisms: (1) a **CLAUDE.md pointer + prefer-approved authoring rule** — the authoritative
baseline, mirroring how the reference-document overview is surfaced today — and (2) a best-effort
`SessionStart` hook that loads `INDEX.md` the way `MEMORY.md` loads. If the harness honours the hook,
surfacing is automatic; if it does not, the pointer still delivers. Phase 3 verifies which and
records the outcome, so the follow-up plan inherits a known-good surfacing mechanism.

### D4 — Generator fails on a headerless shared script

Discoverability rots if the convention is optional. The generator therefore **fails** when a shared
script lacks the `# when:`/`# usage:`/`# approved:` header — the same forcing function skills get
from `skill-review`. But a hard fail is only safe once the existing corpus complies, so Phase 2 is a
dedicated backfill pass, and a `bats` invariant asserts every shared script carries a header so a
future addition cannot silently regress. The generator lists **all** offenders in one run (not
fail-fast) so backfill is a single sweep.

### D5 — Release kind: patch

The plan changes only `.claude/` tooling and ships no Swift public-API surface, matching the
0.3.10–0.3.13 tooling patches. The concrete version is computed at land as `max origin tag +
patch` (≥ `0.3.14`); it is not hard-coded here.

---

## Phase 0 — Housekeeping

### Goal

Confirm a clean-enough tree on `wt/slot1`, verify the max tag, and commit only this plan's own
files — leaving edits owned by concurrently-running agents untouched.

### Prerequisites

`0.3.13` (`2026-07-29-verified-git-bug-store-migration-and-mechanical-land`) landed and tagged — the
current max origin tag (`0.3.12`, `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk`,
landed just before it).

### Steps

1. Run the worktree pre-flight (`enforce-worktree-branch.sh --preflight --rebase`); HALT if
   non-zero. (Note: other agents are active in this worktree tree; if the rebase is blocked by a
   concurrent-agent edit, fall back to `--preflight` and proceed, committing only this plan's files.)
2. `git status` — confirm the additions to commit are exactly this plan file and its `plans/INDEX.md`
   row. **Do not** stage or commit any file owned by another agent (e.g. a concurrent
   `.claude/skills/gh-pr-merge/SKILL.md` edit); leave it in place.
3. Confirm the max tag: `git tag --sort=-v:refname | head -1` == `0.3.13`.
4. Confirm the design spec `docs/specs/2026-07-29-session-script-mining-design.md` is already
   tracked (it is); this plan references but does not modify it.

### Checklist

- [x] Worktree pre-flight passed (or `--preflight` fallback documented) on `wt/slot1`
- [x] Only this plan's files staged/committed; concurrent-agent edits left untouched
- [x] Max tag is `0.3.13`
- [x] `markdownlint` clean on the committed plan file

---

## Phase 1 — Header convention + `build-executable-index.sh`

### Goal

Lock the standard executable header block and deliver the generator that harvests it (plus workflow
`meta`) into a unified, approved-first `.claude/scripts/INDEX.md`.

### Interfaces

- **Consumes:** existing `.claude/scripts/*.sh` (for header parsing); `.claude/workflows/*.js`
  `export const meta = { name, description, whenToUse? }` — `whenToUse` is **optional** in the
  workflow-create contract (only `name`/`description` are required, and none of the 4 current
  workflows set it), so the generator's WHEN summary uses `whenToUse` when present and falls back to
  `description` otherwise; the `.claude/settings.json` push/approval allow-list (to determine a
  script's `approved` status); `route-verify`'s `assert-route.sh` harness.
- **Produces:** the locked header convention (`# when:` / `# usage:` / `# approved:`), documented in
  a reference the generator and `script-review` both cite; `.claude/scripts/build-executable-index.sh`
  (generator); `.claude/scripts/INDEX.md` (its output shape); the decision functions
  `header_is_present`, `approval_status`, and `sort_key` (a per-entry key string, approved-rank then
  path) — each with `route-verify` fixtures.

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Define and document the header convention — three fields, in this order, as the first comment
   lines after the shebang:

   ```bash
   #!/opt/homebrew/bin/bash
   # when: <WHEN-only triggers — the script analog of a skill description:>
   # usage: <invocation signature, e.g. build-executable-index.sh [--check]>
   # approved: <yes|no — whether an allow-list entry lets it run without a fresh prompt>
   ```

   Document the field semantics in a reference the generator and `script-review` share (e.g.
   `.claude/scripts/lib/executable-header.md` or a `references/` doc under the owning skill).
   Workflows carry no bash header — the generator reads their `meta` instead.
2. Write `build-executable-index.sh` (brew bash-5, `set -euo pipefail`, `$REPO` via
   `git rev-parse --show-toplevel`):
   - enumerate shared scripts (`.claude/scripts/*.sh`) and workflows (`.claude/workflows/*.js`);
   - for each `.sh`, parse the three header fields; **fail** (non-zero, listing every offender) if a
     shared script has no `# when:` header;
   - for each `.js`, harvest `meta.name` / `meta.description` / `meta.whenToUse`; the WHEN summary is
     `meta.whenToUse` when set, else `meta.description` (`whenToUse` is optional and unset on every
     current workflow, so the fallback is the normal path today);
   - resolve `approved` from the allow-list;
   - emit `.claude/scripts/INDEX.md` — a table with columns `kind` (`script`|`workflow`), `when`
     summary, `path`, `approved` — **approved-first**, then sorted by path (deterministic).
3. Support a `--check` mode that regenerates to a temp file and diffs against the committed
   `INDEX.md`, exiting non-zero on drift (so a later land gate / `bats` case can assert the index is
   up to date).
4. Add `bats` coverage (generator behaviour) + `route-verify` fixtures for the decision functions.
   `route-verify` asserts one route function emitting one label per fixture state, so express each as
   a per-input pure function: `header_is_present` (present / missing), `approval_status` (approved /
   not), and `sort_key` — a per-entry key string (e.g. `<approved-rank>\t<path>`) whose lexical order
   yields approved-first, then path, rather than a whole-corpus sort. Assert byte-stable output across
   two runs on the same corpus via `bats`.

### Checklist

- [x] Header convention (`# when:`/`# usage:`/`# approved:`) documented in a shared reference
- [x] `build-executable-index.sh` emits `INDEX.md` (kind, when, path, approved; approved-first, then path)
- [x] Generator **fails** listing every headerless shared script; `--check` mode exits non-zero on drift
- [x] Verified by — `route-verify` fixtures (`header_is_present`, `approval_status`, and `sort_key` expressed as a per-input function emitting one key string: `approved` rank then path) + a `bats` case asserting byte-stable output across two runs
- [x] `shellcheck` clean; `shfmt -d` no diff (`-i 4 -ci`) on changed scripts
- [x] `markdownlint` clean on the produced header-convention reference doc (+ `check-doc-links.sh` if it carries links)
- [x] `script-review` run on the generator — a shared `.claude/scripts/*.sh`, so review it explicitly here even though script-review's stated scope isn't widened to shared scripts until Phase 4 (SDO dimension also added Phase 4)

---

## Phase 2 — Backfill + first INDEX

### Goal

Bring the whole existing shared-script corpus into compliance with the header convention, generate
the seed `INDEX.md`, and lock the corpus green with a coverage invariant.

### Interfaces

- **Consumes:** `build-executable-index.sh` (Phase 1) and its header convention; every existing
  `.claude/scripts/*.sh`.
- **Produces:** a `# when:`/`# usage:`/`# approved:` header on every shared script; the first real
  `.claude/scripts/INDEX.md`; a `bats` invariant asserting no shared script is headerless.

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Run `build-executable-index.sh` to list every headerless shared script (the offender list).
2. For each, author an accurate three-field header — `# when:` states WHEN to reach for it (not
   what it does), `# usage:` the invocation signature, `# approved:` from the allow-list. Preserve
   each script's existing purpose comment; the header is additive.
3. Regenerate `INDEX.md` and review it: every shared script + every workflow present, approved-first,
   WHEN summaries crisp.
4. Add a `bats` invariant: `build-executable-index.sh` exits zero on the real corpus (i.e. no shared
   script is headerless), so a future headerless addition fails the suite.

### Checklist

- [x] Every shared `.claude/scripts/*.sh` carries the three-field header (accurate WHEN triggers)
- [x] `INDEX.md` generated and committed; approved-first; all shared scripts + workflows listed
- [x] Verified by — a `bats` invariant asserting `build-executable-index.sh` exits zero on the real corpus
- [x] `script-review` run over the newly-headered shared scripts (the edit is header-only/additive, but the WHEN triggers are new prose and get the discoverability review — the same dimension Phase 4 formalizes)
- [x] `shellcheck` clean; `shfmt -d` no diff on any newly-headered script
- [x] `markdownlint` clean on `INDEX.md`

---

## Phase 3 — Surfacing + prefer-approved rule

### Goal

Make the index visible before authoring: add the CLAUDE.md pointer + prefer-approved authoring rule
(authoritative baseline) and a best-effort `SessionStart` hook that loads `INDEX.md`.

### Interfaces

- **Consumes:** `.claude/scripts/INDEX.md` (Phase 2); `CLAUDE.md`; `.claude/settings.json` hook
  registrations + the absolute-path `PostToolUse` guard.
- **Produces:** a CLAUDE.md pointer + "consult INDEX before authoring; prefer an approved match;
  author new only if nothing fits" rule; a `SessionStart` hook command (relative path) loading
  `INDEX.md`; a recorded verdict on whether the hook fires.

### Prerequisites

Phase 2 checklist all `[x]` (a real `INDEX.md` exists to surface).

### Steps

1. Add a concise **CLAUDE.md pointer + prefer-approved rule** under Tools/Working-guidelines: point
   at `.claude/scripts/INDEX.md`; state the discipline (consult before authoring a script/one-liner;
   prefer an approved indexed match; author new only when nothing fits). Keep CLAUDE.md a map — a few
   lines, no duplicated procedure.
2. Register a `SessionStart` hook in `.claude/settings.json` that emits/loads `INDEX.md`, using a
   **relative path** via `$CLAUDE_PROJECT_DIR` — correct practice mirroring the existing
   `block-raw-build.sh` `PreToolUse` entry (note the absolute-path `PostToolUse` guard only inspects
   `.permissions.allow[]`, not `hooks[].command`, so it does not gate this registration either way).
   Model the registration shape on that `block-raw-build.sh` entry.
3. **Verify whether the hook fires** (start a fresh session / inspect harness behaviour). Record the
   outcome in the phase notes: if it fires, surfacing is automatic + pointer-backed; if it does not,
   the pointer is the delivered mechanism and the hook is left as a documented best-effort no-op for
   the follow-up plan to revisit. Either way the acceptance is met by the pointer (D3).
4. Confirm the `PostToolUse` absolute-path guard still passes on the edited `settings.json`.

### Checklist

- [x] CLAUDE.md carries the INDEX pointer + prefer-approved rule; stays a map (a pointer, not duplicated procedure — no net growth beyond the few added lines)
- [x] `SessionStart` hook registered with a relative `$CLAUDE_PROJECT_DIR` path; `settings.json` still valid (the absolute-path guard inspects only `.permissions.allow[]`, so it does not gate the hook)
- [x] Whether the hook fires is verified and recorded; the pointer delivers surfacing regardless (D3)
- [x] `markdownlint` clean on CLAUDE.md; `check-doc-links.sh` passes; `check-agents-claude-sync.sh` passes if AGENTS.md mirrors CLAUDE.md
- [x] `settings.json` unchanged except the additive hook (existing hooks intact)

---

## Phase 4 — Reviewer SDO dimensions

### Goal

Make new executables born discoverable: add a discoverability (SDO) dimension to `script-review`
and a `meta`/`whenToUse` quality dimension to `workflow-review`.

### Interfaces

- **Consumes:** `script-review/SKILL.md` (its check sequence); `workflow-review/SKILL.md` (its
  structure check that today only asserts `meta` presence); the header convention reference (Phase 1);
  `skill-review`'s SDO criteria as the mirror rubric.
- **Produces:** a widened `script-review` scope (its `description:` + intake extended from
  `.claude/skills/*/scripts/*.sh` to also cover the shared `.claude/scripts/*.sh` corpus this plan
  targets — currently script-review is scoped to skill-local scripts only); a `script-review`
  discoverability step (header present + crisp WHEN triggers; headerless or vague-WHEN = Must-fix); a
  `workflow-review` `meta`/`whenToUse` quality step; any supporting signal a `route-verify` fixture
  can assert.

### Prerequisites

Phase 1 checklist all `[x]` (the header convention is locked); Phase 2 recommended (a compliant
corpus to review against).

### Steps

1. **Widen `script-review`'s scope** to the shared-script corpus this plan targets: its `description:`
   and intake today name only `.claude/skills/*/scripts/*.sh` (skill-local scripts), but the
   discoverability dimension and this plan's generator both live in `.claude/scripts/*.sh`. Extend the
   `description:` + intake to cover shared scripts as well (keep the `description:` WHEN-only), so the
   corpus the new dimension reviews matches script-review's stated scope. Then add a **discoverability
   dimension**: assert the three-field header is present and that `# when:` states crisp WHEN triggers
   (not a paraphrase of behaviour). A missing header is **Must-fix**; a vague WHEN is Should-fix. Cite
   the shared header-convention reference so the bar is one source of truth. Mirror the
   wording/severity of `skill-review`'s existing SDO dimension.
2. Add a **`meta`/`whenToUse` quality dimension** to `workflow-review`: beyond the current presence
   check, assess that `meta.description`/`meta.whenToUse` read as triggering conditions (WHEN), not a
   capability list — the workflow analog of the same SDO bar.
3. Where a check is deterministic (e.g. "header present"), express it as a small decision function
   with a `route-verify` fixture rather than prose, per the repeatable-process principle.

### Checklist

- [x] `script-review`'s `description:` + intake widened to cover the shared `.claude/scripts/*.sh` corpus (description stays WHEN-only)
- [x] `script-review` flags a headerless script (Must-fix) and a vague-WHEN header (Should-fix)
- [x] `workflow-review` assesses `meta`/`whenToUse` **quality**, not just presence
- [x] Both dimensions cite the shared header-convention / SDO bar (one source of truth)
- [x] Verified by — a `route-verify` fixture for the deterministic "header present" decision (present → pass, missing → Must-fix)
- [x] `skill-review` run on `script-review` and `workflow-review` (their descriptions stay WHEN-only)
- [x] `markdownlint` clean; `check-doc-links.sh` passes on the edited skill bodies

---

## Phase 5 — Docs, PROJECT.md, CHANGELOG

> **Title note:** the plan template names the second-to-last phase "Exports, Docs, CHANGELOG". This
> is a tooling/meta plan with no Swift public-API exports, so — following the `0.3.11` land precedent
> — the phase is the domain-appropriate "Docs, PROJECT.md, CHANGELOG". Not template drift.

### Goal

Record the new discovery surface in the project docs, wire the CLAUDE.md pointer into the reference
map, add the CHANGELOG entry, and pass `/context-review`.

### Interfaces

_No Consumes/Produces block — a docs-only phase that consumes no scripts and produces no new
interface, mirroring the template's Docs phase (the only numbered phase without an Interfaces block)._

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Update `.claude/PROJECT.md` mechanism / skill tables: `build-executable-index.sh`,
   `.claude/scripts/INDEX.md`, the header convention, the `SessionStart` surfacing, and the new
   `script-review`/`workflow-review` SDO dimensions.
2. Confirm the CLAUDE.md pointer (Phase 3) is coherent with the reference-document overview; add a
   row for `.claude/scripts/INDEX.md` if that table lists surfaced catalogs, or mark N/A with a
   reason. Keep CLAUDE.md a map.
3. Run `/context-review`; resolve all Must-fix items (skill descriptions WHEN-only; CLAUDE.md a map).
4. Verify a CHANGELOG entry exists for **every** prior phase (1–4) and backfill any that are missing —
   not just append the current phase (this repo has repeatedly landed tooling plans with missing/late
   CHANGELOG entries). Advance the Evolution progress table.
5. Sweep CLAUDE.md/AGENTS.md for stale references introduced by Phases 1–4; run
   `check-agents-claude-sync.sh` if either changed.

### Checklist

- [x] PROJECT.md tables reflect the generator, INDEX, header convention, surfacing, and SDO dimensions
- [x] CLAUDE.md pointer coherent with the reference map; CLAUDE.md stays a map
- [x] `/context-review` run; all Must-fix items resolved
- [x] CHANGELOG verified to carry an entry for every prior phase (1–4), gaps backfilled; Evolution table advanced
- [x] `markdownlint` clean; `check-doc-links.sh` passes; `check-agents-claude-sync.sh` passes if CLAUDE.md/AGENTS.md touched

---

## Phase 6 — Commit & Tag

### Goal

Land the plan with a land-time-computed patch version tag (≥ `0.3.14`) via the master-safe land:
Claude prepares the PR, the maintainer merges, and the bot pushes the tag ref.

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. `git status` — confirm the working tree is clean (apart from any concurrent-agent files, which are
   not this plan's to commit).
2. Run `plan-land-prep.sh` (prospective patch version ≥ `0.3.14`; not hard-coded, `0.3.13` is taken):
   stamps `> **Landed:** X.Y.Z`, fills the INDEX row additively, appends implementation history,
   squashes the branch into one reviewable commit.
3. Review the single diff; open the PR via `gh-pr-create` (canonical plan-final title,
   prospective-version body); pass `gh-pr-review`; **STOP** for the maintainer's merge.
4. After the maintainer merges, run `plan-tag-on-merge.sh`: assert `actual == prospective`, push the
   annotated tag ref (with `plan:` trailer), run `plan-cutover.sh`. Confirm the tag is on the master
   merge commit and `plans/INDEX.md` reflects the version.

### Checklist

- [x] Working tree clean (this plan's files only)
- [ ] `plan-land-prep.sh` stamped `Landed:` + filled INDEX additively; single reviewable squash commit _(delegated to the orchestrating land workflow)_
- [ ] PR opened with canonical title + prospective version; `gh-pr-review` clean; STOPPED for the maintainer's merge (Claude did not merge) _(delegated to the orchestrating land workflow)_
- [ ] Version computed at land (patch bump ≥ `0.3.14`); not hard-coded _(delegated to the orchestrating land workflow)_
- [ ] After merge: bot pushed only the annotated tag ref (`plan:` trailer) on the master merge commit; nothing pushed to `master` _(delegated to the orchestrating land workflow)_
- [ ] `plans/INDEX.md` Version column reflects the landed tag _(delegated to the orchestrating land workflow)_

---

## Open Questions

- **Does the harness honour a `SessionStart` hook?** Not a hook type in use today. Phase 3 verifies
  and records the outcome; the CLAUDE.md pointer is the acceptance-bearing baseline regardless (D3).
  A confirmed-working hook is inherited by the follow-up supply-side plan.
- **The concrete "DO bar" for the `script-review` SDO dimension** — what counts as a below-bar
  `# when:` (so the dimension flags real gaps, not stylistic nits). Align with `skill-review`'s SDO
  criteria; `/plan-review` should confirm the bar before Phase 4.
- **Header-convention reference home** — a `.claude/scripts/lib/executable-header.md` sidecar vs a
  `references/` doc under the owning skill. Default to a shared `lib/` sidecar so both the generator
  and `script-review` cite one file; confirm during `/plan-review`.
- **Should skill-local scripts eventually join the index?** D2 excludes them for now (discovered via
  their skill); revisit if the follow-up mining plan surfaces skill-local duplicates.

---

## Implementation History

- `f5a1657` Plan 2026-07-30-executable-discovery-optimization-index-and-surfacing · Phase 1 — Header convention + build-executable-index.sh
- `c5d8fd1` Plan 2026-07-30-executable-discovery-optimization-index-and-surfacing · Phase 1 — mark checklist complete
- `56623a6` Plan 2026-07-30-executable-discovery-optimization-index-and-surfacing · Phase 1 — re-chain build-executable-index.bats into the aggregate runner
- `727cb7f` Plan 2026-07-30-executable-discovery-optimization-index-and-surfacing · Phase 2 — Backfill + first INDEX
- `603ca27` Plan 2026-07-30-executable-discovery-optimization-index-and-surfacing · Phase 3 — Surfacing + prefer-approved rule
- `8f2b662` Plan 2026-07-30-executable-discovery-optimization-index-and-surfacing · Phase 4 — Reviewer SDO dimensions
- `cf611dd` Plan 2026-07-30-executable-discovery-optimization-index-and-surfacing · Phase 5 — Docs, PROJECT.md, CHANGELOG
- `6d2d9b5` Plan 2026-07-30-executable-discovery-optimization-index-and-surfacing · Phase 6 — Commit & Tag (land delegated to orchestrating workflow)
