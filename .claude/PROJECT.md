# InductiveKeyPath — Project Context

This file is the authoritative index for skills and agents working in this project.
Read it first at the start of any plan or phase work. It tells you what to read next.

---

## Purpose

InductiveKeyPath is a Swift library implementing typed optics — Lenses, Prisms, Traversals, and their compositions — expressed entirely through Swift's static type system, generics, and macros. No `Any`, no `@escaping`, no class inheritance. Development proceeds through a numbered sequence of plans, each delivering one tier of the optics hierarchy. The library is never "done"; each plan builds on the last.

---

## Reference Documents

Read in this order before any plan creation, plan review, or phase implementation work:

| # | File | Why |
|---|---|---|
| 1 | `VisionSupplement.md` | Category-theoretic foundations; Q-property requirements every new type must satisfy |
| 2 | `Vision.md` | Cross-plan constraints, canonical Swift API examples, naming conventions, Implementation Roadmap |
| 3 | `GeneralizedAlgebraicDataTypes.md` | GADT limitations in Swift that shape macro design requirements |
| 4 | Most recent prior plan file | Completed phase structure, architectural decisions, skills created in the prior plan |
| 5 | `CHANGELOG.md` | Which phases are already recorded as complete |

Derive all naming conventions, operator reservations, and type-hierarchy rules from these documents. Do not encode project-specific vocabulary into skills — read it here.

---

## Plan and Phase Numbering

Plan **labels** are date-prefixed slugs; **phases** stay Dewey-decimal (interpolatable). A label names the plan file and its cross-references — nothing more. It is deliberately unlike a semver so `0.3.7` is unambiguously a version everywhere it appears (Plan 3.8, D1).

### Plan labels (date-slug form)

A new plan is `plans/YYYY-MM-DD-<kebab-title>.md`, where the date is the plan's creation date (`date -u +%F`) and the title is the H1 lowercased with non-alphanumerics collapsed to single hyphens. The grammar the resolvers enforce is:

```text
^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9-]+$
```

| Property | How the form delivers it |
|---|---|
| Chronological ordering | leading `YYYY-MM-DD` sorts lexically |
| Collision-resistance | date + title; a genuine same-day, same-title clash appends `-2`, `-3`, … (D5) |
| Readability | kebab title |
| Cannot be mistaken for a version | nothing in the form resembles `X.Y.Z` |

Labels never interpolate: a split becomes a **new** dated slug carrying a `> **Refines:** <label>` header rather than a renumber.

### Version tags and the label↔version binding

Version tags are **standard semver assigned at land**, decoupled from the label (Plan 3.2). At creation a plan declares a **release kind** — `major`, `minor`, or `patch` — via the greppable header line `> **Release:** <kind>` (D2); it rides inside the squash-merged plan file, so the land-time tagger always sees the kind the author chose. At land the concrete version is computed from origin's current maximum semver tag plus that bump (`major → (X+1).0.0`, `minor → X.(Y+1).0`, `patch → X.Y.(Z+1)`). Because the version is read-then-bumped against live tags with a push-collision retry, parallel plans in separate worktrees land race-correctly regardless of merge order. The first plan to declare `major` cuts `1.0.0`.

The binding "this label shipped as this version" is stamped into **two immutable places at land** (Plan 3.8, D2), and these are the **source of truth**:

1. **`> **Landed:** X.Y.Z`** — stamped into the plan file header directly beneath `> **Release:** <kind>` (plan→version). The `Release:`→`Landed:` pair reads as an audit trail: "declared a patch, shipped as `0.3.7`."
2. **`plan: <label>`** — a line added to the annotated git tag message (version→plan).

Both are greppable in git history in either direction. `plans/INDEX.md`'s Version column mirrors the binding for at-a-glance status but is **never** the source of truth.

### Dewey labels — deprecated, still resolving

The legacy Dewey label form (`PlanN.md`, e.g. `Plan3.md`, `Plan2.2.md`, `Plan4a.md`) is **deprecated** but continues to resolve: every resolver is **dual-form** (Plan 3.8, D3), branching on mutually-exclusive anchored regexes — Dewey `^[0-9]+(\.[0-9]+)*$` **or** the date-slug grammar above. Historical plan files on this branch were retrofitted to date-slugs (D4), **including the former `Plan3.8.md` boundary (D6, later reversed) — no plan file retains a Dewey name.** The dual-form resolvers remain solely so historical Dewey labels still resolve — most importantly the `plan: Plan3.8` trailer on the immutable `0.3.8` tag, which is never rewritten.

Removing the Dewey branch is out of scope for Plan 3.8 and assigned to a named follow-on **Dewey-removal plan**, whose entry condition is: Plans 3.6 and 3.7 have landed **and** the filename retrofit is complete **and** a grep sweep finds no live Dewey reference. (Legacy semver fallback: a plan with no `> **Release:** <kind>` header lands via the old derive-from-number path, `Plan N → 0.N.0`; Plan 3.2 is the last plan tagged that way, `0.3.2`. Existing tags `0.1.0`–`0.3.2` keep their assigned versions — no back-migration.)

### Phase numbers

Phases within a plan are also Dewey-decimal. A phase `1.2` is an interpolated step between Phase 1 and Phase 2 — added when a phase needs to be split after the plan was written.

Phase 0 (when present) is always housekeeping — uncommitted changes from the prior plan and tag corrections.

---

## Example executables

Run these as part of pre-commit validation (via the `git-commit` skill):

- `InductiveKeyPathExamples`
- `KeyPathAlgebraExamples`

---

## Mechanism scripts

Deterministic checks live under `.claude/scripts/` (the repo's mechanism-script home, per the
repeatable-process principle). Beyond the pre-existing `enforce-worktree-branch.sh` and
`parse-plan-id.sh`, Plan 3.6 added two doc-integrity guards (bash 5, `bats`-tested under
`.claude/scripts/tests/`):

| Script | Role |
|---|---|
| `check-doc-links.sh` | Fails on any dangling relative `*.md` link across tracked markdown; blocking after a redirect stub is placed |
| `check-agents-claude-sync.sh` | Fails when the worktree→branch table or hard-constraint markers drift between `AGENTS.md` and the canonical `CLAUDE.md` |

Plan `2026-07-28-plans-as-a-git-bug-backed-crdt-dag` added the git-bug plan-tracking suite
(bash 5, `jq`, `bats`-tested; grammar reference: `plan-archive` →
`references/gitbug-plan-grammar.md`). Plan `2026-07-29-plan-dag-hardening-self-triage`
hardened it: **every** git-bug store access — read and write — now routes through the single
sourced helper `.claude/scripts/lib/gitbug-store-lock.sh`, which exposes `with_store_lock`
(one exclusive `flock` over `${GITBUG_STORE_LOCK:-.git/plan-bug-store.lock}`) plus the
bounded-retry `with_gitbug_lock`. The shared lock is mandatory because git-bug's read path
deadlocks under contention (D5); a helper never re-wraps a lock a parent already holds (a
child re-acquiring the same `flock` self-deadlocks).

Plan `2026-08-02-git-bug-cs-performance-analysis-and-store-access-audit` tightened the
**critical-section contract**: prep outside the lock → flock → one short CLI (or a documented
`atomic-multi` body) → **release fd 9 before return** → handle results unlocked. Optional CS
trace fields are dual metrics `wait_ms` / `hold_ms` (`GITBUG_CS_TRACE` /
`GITBUG_CS_TRACE_FILE`). Budgets and stress: `check-gitbug-cs-budget.sh`,
`bench-gitbug-cs.sh` / `--parallel`. Full site inventory:
`.claude/scripts/references/gitbug-store-access-inventory.md`.

Plan `2026-08-03-git-bug-import-batching-and-issue-skill-foundation` established the
**issue lifecycle interface**: `issue-create.sh` is the canonical agent-facing create path for
both `kind:bug` and `kind:plan` (D1); `plan-bug.sh cmd_import` batches all CRDT ops for one
plan under a single `with_gitbug_lock` (D2); CS hold budget tightened to 500ms (5× measured
p95=98ms, D4); `issue-triage` and `issue-review` skills provide the enumerate/update/close
layer. The `plan-import.sh` loop now delegates store writes via `issue-create.sh --kind plan`,
replacing the old `plan-bug.sh cmd_new` + `cmd_phase_add × N` pattern. **Agents must not
call `file-bug.sh` or `plan-bug.sh` directly for creation** — always route through
`issue-create.sh`.

Plan `2026-07-29-verified-git-bug-store-migration-and-mechanical-land` **built the
migration spine** (`plan-import` / `plan-cutover` / `plan-migrate`): import one plan per
fresh git-bug process (chunk + per-plan timeout + resumable skip-done) around the git-bug
0.10.1 bleve deadlock (**0.10.1 is latest — no upstream fix**). The reversible `SOURCE=file`
fallback remains for any not-yet-imported label. That plan also promoted the additive
single-row INDEX edit into `plan-index.sh set-row` (reachable under partial ignition; never
the whole-file regen that dropped 28 rows in `0.3.10`).

Plan `2026-07-30-plan-tracking-store-health-and-shell-safety-hardening` **hardened store
health**: `landed:` ⇒ git-bug `closed` (back-fill + land-path close), kind-scoped
ref-based enumeration (bleve `ls` is incomplete), review-approval import so in-progress
plans resolve `SOURCE=gitbug` and `phase-ledger` flips fire, and a zsh-hazard `PreToolUse`
guard. `kind:plan` and `kind:bug` are disjoint views (`plan-bug-enumerate.sh --kind`).

| Script | Role |
|---|---|
| `lib/gitbug-store-lock.sh` | Sourced helper — the single definition of `with_store_lock` (exclusive store `flock`, **release-before-return**, optional `wait_ms`/`hold_ms` CS trace) and `with_gitbug_lock` (bounded write-retry); every plan-tracking script sources it and routes all git-bug access through it (D1) |
| `bench-gitbug-cs.sh` | CS measurement: single-op / multi-same / multi-fresh probes; `--parallel` workers×ops stress with hang/timeout/lock-error counts |
| `check-gitbug-cs-budget.sh` | Gate hold/wait p95 against env ceilings (`GITBUG_CS_HOLD_P95_MAX_MS` / `GITBUG_CS_WAIT_P95_MAX_MS`); on-demand + PR checklist (not every commit by default) |
| `references/gitbug-store-access-inventory.md` | Canonical audit of every `git bug` / lock site under `.claude/` (not indexed by `build-executable-index.sh`) |
| `plan-labels.sh` | Single source for the reserved label vocabulary (`kind:plan`/`kind:bug`, `type:`, `slug:`, `release:`, `landed:`, `priority:high\|med\|low`, `phase/<slug>:<state>`) and the phase-comment `node`/`deps` header grammar (emit/validate/parse) |
| `plan-bug.sh` | Write path over `git bug`: `new`/`phase-add`/`phase-status`/`land`/`finish-land`; multi-step mutations are short `atomic-multi` under `with_store_lock` + `with_gitbug_lock`; `land` tags **outside** the flock then stamps+closes under a short CS; `finish-land` is the post-tag half used by `plan-tag-on-merge` (bug `60ad96f`) |
| `plan-bug-backfill-close.sh` | Idempotent one-shot: close every `kind:plan` bug that carries `landed:` but is still open (chunked, timeout-guarded); asserts the `landed ⇒ closed` invariant |
| `plan-bug-enumerate.sh` | Kind-scoped store listing via `refs/bugs/*` (not bleve `ls`); `--kind plan\|bug` is the only sanctioned list path so a plan never appears in a bug view (D6) |
| `plan-project.sh` | Read path (projector): `plan <id>` → `plans/<slug>.md`, `index` → `plans/INDEX.md`, `ready <id>` → ready/blocked report; byte-stable idempotent output; `plan`/`ready` take **one** locked `bug show` then format unlocked |
| `plan-import.sh` | Additive migration: `import` (file → plan-bug), `retro-label` (stamp `kind:bug`), `round-trip` (semantic gate); also the review-approval import hook (`plan-review`); `--dry-run`-able; git-bug access under `with_store_lock` |
| `plan-cutover.sh` | Store-**ignition** step (D2): `chunked`/`migrate` import one plan per **fresh git-bug process** under a per-plan `CUTOVER_PLAN_TIMEOUT`, resumable (skip already-ignited), to engineer around the git-bug 0.10.1 bleve deadlock; `verify` (`KIND_PLAN_COUNT=` + `SOURCE=gitbug` for a date-slug); gated on `round-trip`; wired into the land path (best-effort non-blocking there, D6); idempotent, additive, reversible (files stay; `SOURCE=file` fallback preserved) |
| `plan-migrate.sh` | The per-plan **verified migration loop**: for each `plans/*.md` runs the chunked import, then verifies `SOURCE=gitbug` **and** a `kind:plan` bug for the slug **and** a byte-stable projection before advancing; fail-fast per invocation (STOPs + names the wedged plan), idempotent + resumable across re-runs to the all-`SOURCE=gitbug` hard bar (D1); all git-bug access under `with_store_lock` |
| `plan-resolve.sh` | Single cutover routing point: resolves a label to `SOURCE=gitbug\|file` + `PLAN_BUG_ID`; a not-yet-imported (or Dewey) plan routes `SOURCE=file`, the reversible fallback; store read under `with_store_lock` |
| `plan-stop-triage.sh` | `plan-implement` self-triage (D3): on a genuine STOP, maps the stop-cause class → `priority:high\|med\|low`, computes a stable `plan+phase+class` signature, and files exactly one de-duplicated `kind:bug` carrying the captured handoff — never on clean completion; all git-bug access under `with_store_lock` |

Plan `2026-07-29-scripted-master-safe-pr-landing-and-bot-commit-identity` added the
**master-safe land spine** (bash 5, `bats`-tested). The land is now fully scripted and Claude
never reaches `master`: the concrete version is computed **on the branch** (max origin tag +
declared bump) and baked into the PR squash commit before merge (D1); the maintainer is the
only party that merges (D5); after merge the bot pushes only the annotated **tag ref** (I6 —
a tag targets `refs/tags/*`, never `refs/heads/master`, so the ruleset permits it). Design
spec: `docs/specs/2026-07-29-scripted-master-safe-pr-landing-design.md`.

| Script | Role |
|---|---|
| `assert-bot-identity.sh` | Land-preflight: reads `gh api user --jq .login` + the repo `permissions.admin` and HALTs unless the active identity is the non-admin bot `rvsrvs-reduced` (`login == bot && admin == false`) — mechanical proof Claude has no `master`-bypass permission (D2). After identity passes, configures **repo-local SSH commit signing** (`gpg.format=ssh`, `user.signingkey` → `$BOT_SIGNING_KEY` defaulting to **`~/.ssh/rvsrvs-reduced` — the same key as auth, not a separate `*-signing` path**, `commit.gpgsign=true`) after proving the key can sign (`ssh-keygen -Y sign`); missing/unusable key HALTs with provisioning instructions (`2026-07-30-land-path-hardening` Phase 3 / D3 / `6d28713`) |
| `hooks/block-master-push.sh` | `PreToolUse` `Bash` hook (modelled on `block-raw-build.sh`): denies any `git push` whose refspec resolves to `master` (`:master`, `HEAD:master`, `origin … master`, force + `refs/heads/master` variants); allows `wt/*` branch and tag pushes (D3, defense-in-depth alongside the narrowed push allow-list) |
| `plan-land-prep.sh` | On-branch PR prep: takes the plan label + final phase as **explicit** args (no title parse, kills the `9bdba6a` class), computes the prospective version (`next-version.sh --bump <kind>`), stamps `> **Landed:**` (`plan-final-tag.sh --stamp-landed` — idempotent for `SOURCE=gitbug`), appends history (hardened `plan-log.sh` anchor), and squashes the branch to one reviewable commit; **never stages `plans/INDEX.md`** (INDEX deferred to post-merge fill / correction PR — Plan `2026-07-30-index-master-only-land-fill` D1/D8); idempotent/re-runnable (D6 pre-merge reconcile) |
| `plan-tag-on-merge.sh` | The bot's post-merge step (D5/D6), run **only when told the merge is done**: verifies the PR is `MERGED` (`gh pr view --json state,mergeCommit`), recomputes the **actual** version, **asserts `actual == prospective`**, pushes only the annotated tag ref (`tag-release.sh`, collision retry + `plan:` trailer) on the merge commit, then **post-tag asserts** the tag object equals `MERGE_COMMIT` and is an ancestor of `origin/master` (else deletes the tag and HALTs — `14a41a0`), then best-effort cutover and **`plan-bug finish-land`** (stamp `landed:` + close — bug `60ad96f`). **INDEX fill is off by default** (`INDEX_FILL=skipped`); pass `--index-fill` only when a human catalog row is wanted. On version drift it opens a correction PR and never pushes `master` |
| `plan-index-fill-on-land.sh` | **Optional** catalog fill (Plan `2026-07-30-index-master-only-land-fill` D6/D7): ensure row + `plan-index set-row`; commits only `plans/INDEX.md` on `index-fill/<plan>-<version>` via worktree; push + correction PR; never `master`. Not on the default land path — version truth is plan `Landed:` + tag + git-bug |

Plan `2026-07-30-coding-standards-split` added the **scripting-language policy guard** (bash 5,
`bats`-tested) that enforces the one interpreter policy — mechanism scripting is brew bash-5 only
(`#!/opt/homebrew/bin/bash`; never zsh, stock `/bin/bash` 3.2, or bare `bash`); JavaScript is
harness-only (`.claude/workflows/*.js`); no Python/Perl — at both commit-gate and authoring time
(D5). Tool-shell hardening also denies unwrapped `mapfile`/`readarray` in the raw agent tool
shell. A genuinely required exception goes through the `coding-standards` →
`references/governance/` path.

| Script / hook | Role |
|---|---|
| `check-scripting-language-policy.sh` | Deterministic guard: over a file set (git-commit's staged set, or the tracked repo minus generated/vendored prune prefixes) it fails on a shell script lacking the bash-5 shebang, a `.js` outside `.claude/workflows/`, or a tracked `.py`/`.pl`. Wired into the `git-commit` non-Swift gate; the interpreter set is a single `EXTRA_INTERP` array so it extends (e.g. Ruby) without restructuring |
| `hooks/block-scripting-language-policy.sh` | `PreToolUse` hook (modeled on `block-master-push.sh`, registered in `.claude/settings.json` under an `Edit\|Write\|MultiEdit\|Bash` matcher): denies non-harness `.js` writes; Bash `python`/`python3`/`perl`; bare `bash` / `/bin/bash` / `zsh`; and unwrapped `mapfile`/`readarray` (must re-enter `/opt/homebrew/bin/bash`) |
| `hooks/block-zsh-hazards.sh` | `PreToolUse` `Bash` hook (store-health plan): denies high-signal zsh hazards in raw agent commands — `mapfile`/`readarray`, assignment to read-only `status`/`path`, unguarded array expansion into `--fix`/`rm`/`--restore` — with a remedy pointing at brew bash-5 scripts / `/opt/homebrew/bin/bash -c` |

Plan `2026-07-30-executable-discovery-optimization-index-and-surfacing` added the **executable
Discovery-Optimization surface** (bash 5, `bats`-tested; `route-verify` fixtures) — the demand side
of the design's two-sided optimization (spec
`docs/specs/2026-07-29-session-script-mining-design.md`). It gives shared executables the three
things skills already have: a standard header convention (the script analog of a skill
`description:`), a generator that harvests headers + workflow `meta` into a unified approved-first
catalog, and session surfacing so the catalog is visible before authoring. The **supply side**
(landing-time mining, the git-bug `do/*` backlog, `script-extract` session-mode) is deferred to a
follow-up plan (D1).

| Script / file / hook | Role |
|---|---|
| `lib/executable-header.md` | The locked three-field header convention (`# when:` / `# usage:` / `# approved:`) — the script analog of a skill `description:`; the **single source of truth** both `build-executable-index.sh` and `script-review` cite. A shared `.claude/scripts/*.sh` with no `# when:` header is a hard error (D4); skill-local scripts follow the convention but are not indexed (D2) |
| `build-executable-index.sh` | Generator: enumerates shared `.claude/scripts/*.sh` (parsing the header) + `.claude/workflows/*.js` (harvesting `meta`, WHEN = `whenToUse` else `description`), resolves `approved` from the allow-list, and emits `.claude/scripts/INDEX.md` — a table (kind, WHEN summary, path, approved) sorted approved-first then path (byte-stable). **Fails** listing every headerless shared script; `--check` regenerates to a temp file and exits non-zero on drift. Pure decision functions `header_is_present` / `approval_status` / `sort_key` carry `route-verify` fixtures |
| `INDEX.md` (generated) | The unified approved-first executable catalog (22 shared scripts + 4 workflows), regenerated by `build-executable-index.sh`; a `bats` corpus invariant asserts `--check` exits zero on the real repo |
| `hooks/surface-executable-index.sh` | Best-effort `SessionStart` hook that loads `INDEX.md` into session context as `additionalContext` (relative `$CLAUDE_PROJECT_DIR` path, guard-safe, never fails the session). **Additive** surfacing (D3); the CLAUDE.md pointer + prefer-approved rule is the acceptance-bearing baseline. A `SessionStart` hook fires only at fresh-session start, so it is recorded as best-effort — the pointer delivers regardless |

---

## Skill Configuration

| Skill | Project-local setting |
|---|---|
| `plan-create` | Template: `.claude/skills/plan-create/references/plan-template.md`; prefers code-based acceptance criteria (`law-verify`/snapshot/`Vision.md` example) over prose restating a testable property; template carries an optional "Verified by" reference line; `parse-args.sh` blocks a Dewey-form label for a new plan (exit 2, `--allow-dewey` escape hatch), steering authors to date-slugs — resolvers stay dual-form and untouched (D4) |
| `plan-review` | Evaluates a plan file for structural conformance before Phase 1; flags a prose acceptance criterion that restates a `law-verify`/snapshot/example-checkable property (rich-reference dimension); on **Ready to implement** runs idempotent `plan-import.sh import --file` so the plan resolves `SOURCE=gitbug` and live `phase-ledger` flips activate (`e636deb`) |
| `phase-implement` | Drives a single phase end-to-end including build, format, lint, code-review, commit; reads completion and flips per-phase status via the git-bug `phase/<slug>:<state>` label (file-checklist fallback for an un-imported plan) |
| `phase-ledger` | The durable audit/resume trace is the git-bug `phase/<slug>:complete` label set (in `refs/bugs/*`), not a `.claude/progress/*` file; plan-start reads `plan-project.sh ready`, post-commit flips the label + regenerates the projection |
| `plan-implement` | Drives all phases of a plan end-to-end via Workflow; per-phase review gate; Discover keys completion off the plan-file checklist `[x]` marks and commit-verify gates on the `Phase N` commit + clean tree (no retired `.claude/progress` dependency, `af2bd3c`); a genuine STOP surfaces the phase agent's captured handoff (`d9d2614`) and routes through `stopWithTriage` → `plan-stop-triage.sh` to auto-file one prioritized, de-duplicated `kind:bug` (`5eddbb1`, D3) |
| `phase-review` | Verifies a committed phase delivered exactly what was planned (scope, completeness, test validity) against the projected view; the projected `plans/<slug>.md`/`INDEX.md` are always-exempt regenerated artifacts |
| `plan-lifecycle` | Detects plan state from the `kind:plan` bug's phase status labels (via `plan-resolve.sh` → `detect-plan-state.sh`), with the `plans/*.md` checklist as the reversible fallback |
| `plan-archive` | Owns the git-bug grammar reference (`references/gitbug-plan-grammar.md`) and cross-links it from the SKILL body (`bf87a3d`); `plan-index.sh`/`plan-log.sh` delegate to `plan-project.sh` when the kind:plan store is **whole** (INDEX is a generated projection with a do-not-edit banner); under a **partial/empty** store the file-path hybrid banner + `set-row` apply (never whole-file regen; bug `3c9625e`); documents the reversible cutover gate + refs-global rollback trade (D5) and the bleve deadlock workaround (chunk-per-process + timeout + resume) |
| `gh-pr-merge` | **Claude never merges** (`2026-07-29-scripted-master-safe-pr-landing`, D5): the Claude-facing path is a `/gh-pr-review` gate then **STOP** at a merge-ready PR. The maintainer merges; the bot's post-merge step (`plan-tag-on-merge.sh`) then verifies the merge, pushes only the annotated tag ref, and runs `plan-cutover.sh` (store ignition, D2) |
| `gh-pr-create` | For a plan-final PR emits the **canonical explicit** title `Plan <label> · Phase <N> — land <version>` (reused verbatim from `plan-land-prep.sh`, so nothing downstream parses a free-text title, I5) and a body stating the prospective version + "merge is the maintainer's action" |
| `land-branch` | Claude's orchestrated land path ends at a merge-ready PR (push → PR create → PR review → **STOP**); it no longer merges and never pushes `master`. The `--pause-before-merge`/`--resume-after-review` flags are retired (a supplied flag reports a removal notice and continues) |
| `gh-pr-review` | Review-gate advice ends at "the PR is merge-ready; the maintainer merges — Claude never merges or pushes `master`; the bot pushes only the tag ref post-merge" |
| `log-bug` | Stamps `kind:bug` on every new real bug alongside the chosen label so the plan/bug split stays symmetric with `plan-import.sh retro-label` (D3) |
| `issue-create` | **Canonical agent-facing create boundary** (`2026-08-03-git-bug-import-batching-and-issue-skill-foundation`, D1): unified entry point for both `kind:bug` (delegates to `file-bug.sh` unchanged) and `kind:plan` (delegates to `plan-bug.sh import`, batching all CRDT ops under one lock, D2). Agents must never call `file-bug.sh` or `plan-bug.sh` directly for creation. |
| `issue-triage` | Enumerate open `kind:bug` entries, dispatch parallel agent sweep for P0–P3 severity classification, synthesize a structured priority report. Use at session start, after a plan lands, or when asked to prioritize bugs. |
| `issue-review` | Show, add/remove labels on, annotate, or close a single `kind:bug` entry — one mutation per call. Verification after `--close` uses the refs path (`plan-bug-enumerate.sh`), not bleve `git bug ls`. |
| `route-verify` | Verifies route/state-transition contracts against fixtures — which branch a route function emits for a given state, not agent-answer quality (mirrors `law-verify`) |
| `context-review` | The `/doctor` analog; Agent F classifies each standing rule `load-bearing`/`soften-to-principle`/`delete-as-obvious` (bounded by the protected-invariants allowlist), and an optional rightsizing mode quotes `scripts/context-size.sh` line/token estimates + poses the 80%-cut question |
| `skill-creator` | Owns the four **quality dimensions** (trade-offs: discoverability, usability, token efficiency, improvability); authors WHEN-only descriptions; prefers an expressive `description:` + clear parameter/field naming over embedded usage examples (interface-over-examples); carries a verification-loop placement lens + five-step loop-creation checklist + `/verify`-first anti-proliferation nudge, all citing `coding-standards` → `references/context/02-VerificationLoops.md` |
| `skill-review` | Gates **enforceable rules** only (not the four trade-off dimensions); audits SDO/structure/body/resources/workflow-shape/complexity; carries a should-fix interface-over-examples signal; also carries an advisory verification-trigger reliability finding for embedded-check skills (control flow reaches the check + description surfaces it), citing `references/context/02-VerificationLoops.md`'s Embedded pattern |
| `script-review` | `description:` + intake widened (`2026-07-30-executable-discovery-optimization-index-and-surfacing`, Phase 4) from skill-local `.claude/skills/*/scripts/*.sh` to also cover the shared `.claude/scripts/*.sh` corpus (stays WHEN-only). Carries a **Discoverability (SDO)** dimension: the three-field header must be present (missing = Must-fix, doubly blocking on a shared script since `build-executable-index.sh` also fails) and `# when:` must state crisp WHEN triggers (vague = Should-fix); cites `lib/executable-header.md` as the single-source bar and the route-verified `header_is_present` present/missing contract |
| `workflow-review` | Carries a **`meta` discoverability quality (SDO)** dimension (`2026-07-30-executable-discovery-optimization-index-and-surfacing`, Phase 4): beyond the existing `meta` presence check, assesses that the surfaced summary (`meta.whenToUse` if set, else `meta.description`) reads as WHEN-shaped triggers, not a capability list (Should-fix, never Must-fix — mirrors `skill-review`'s SDO severity); recommends a dedicated `meta.whenToUse` when the `description` is unavoidably capability-shaped; cites the shared header-convention bar |
| `learning-capture` | Records a correction for later sessions; escalates a recurrence to a prose hard-rule and, when the lesson is an enforceable check, to a verification loop routed by judgment (deterministic → `/script-extract`, judgment → a verification skill placed via `references/context/02-VerificationLoops.md`) |
| `coding-standards` | A **hub skill** (`2026-07-30-coding-standards-split`): `SKILL.md` is a **navigation map** routing each file-format/task to exactly one per-format hierarchy under `references/`, each numbered locally from `01` (no global gaps) — `swift/{core,embedded,ui,macros,testing}`, `bash/`, `workflow/`, `context/`, `governance/`. The description is WHEN-scoped across Swift/Bash/workflow-JS/context+markdown standards (D9). Verification-loop and context-engineering refs live at `references/context/02-VerificationLoops.md` / `01-ContextEngineering.md`; the exception process + `References`/`Appendices`/`RevisionHistory` trailers live once at `references/governance/` (D10). The one net-new rule is the scripting-language policy (bash-5 only; JavaScript harness-only; no Python/Perl) enforced by `.claude/scripts/check-scripting-language-policy.sh` (git-commit non-Swift gate) + the `.claude/hooks/block-scripting-language-policy.sh` `PreToolUse` hook |

## Wiki federation (2026-07-30)

Forest of independently-versioned GitHub wikis (Brain hub + TypeTheory + Tooling + IKP).
Canonical registry: `rvsrvs/Brain` code-repo root (`wiki-forest.json`). Local regenerable
cache: `.claude/wiki-forest/wiki-forest.json` (gitignored). Scripts under
`wiki-maintenance`: `wiki-forest-preflight.sh`, `wiki-forest-migrate.sh`,
`wiki-forest-sync.sh`, `lib/wiki-slug.sh`; `push-wiki.sh --dry-run` rewrites reserved-prefix
links. Page map: `docs/specs/wiki-federation-page-map.md`.
