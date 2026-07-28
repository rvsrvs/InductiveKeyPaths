# Plan 3.8 — Date-Slug Plan Naming & Label↔Version Binding

> **Release:** patch
> **Landed:** 0.3.8
> **Version target:** assigned at land — computed from origin's max tag via a patch bump. The
> concrete version is deliberately **not** stated here: a plan label is not a version, and pinning a
> look-alike semver in the header would model the very confusion this plan removes (D1/D2).
> **Relationship to Plans 3.6 / 3.7:** *not* a hard dependency. Plans 3.6 and 3.7 are in flight in
> other worktrees under the legacy Dewey scheme and will land as `PlanN.md`. This plan's dual-form
> tooling (D3) is precisely what keeps those in-flight Dewey labels resolving whenever they land, so
> Plan 3.8 can land in any order relative to them. Phase 5's filename retrofit is deliberately
> scoped to plans present on **this** branch to avoid touching the 3.6/3.7 worktrees.

---

## Overview

This is a tooling/meta plan: it modifies the `.claude/` skill, script, and configuration
infrastructure only — it touches no Swift and no library API. It replaces the Dewey-decimal plan
**label** scheme (`PlanN.md`, e.g. `Plan3.8.md`) with a **date-prefixed slug** scheme
(`plans/YYYY-MM-DD-kebab-title.md`) for all plans created from here forward, and it captures the
relationship between a plan's creation **label** and its landing **version** explicitly and
bidirectionally.

The motivation was worked out in the session that produced this plan. Plan 3.2 decoupled the plan
label from the semver version *value* (the version is now computed at land from the declared release
kind), but it left label and version sharing the **same lexical shape** — both look like `3.8`. That
is confusable in two ways: a reader cannot tell whether "`3.8`" names the plan or the version it
shipped as, and nothing durably records the binding "plan-label `3.8` → version `0.3.7`" beyond an
implicit `INDEX.md` row. A plan labelled `3.8` may legally land as `0.3.7`.

Plan 3.8 finishes the decoupling by changing the label **form** so it can never be mistaken for a
semver, and by stamping the label↔version binding into two immutable places at land:

1. **Date-slug labels** (D1) — `plans/2026-07-27-affine-traversal.md`. A date prefix gives
   chronological ordering and collision-resistance; the kebab title gives readability. Nothing in the
   form resembles `X.Y.Z`, so "`0.3.7`" is unambiguously a version, everywhere. This mirrors the
   proven ADR (`NNNN-title` / `YYYYMMDD-title`) convention.
2. **Bidirectional binding** (D2) — at land the tagger stamps `> **Landed:** X.Y.Z` into the plan
   file header (mirroring the existing `> **Release:** <kind>` line) and adds a `plan: <label>` line
   to the annotated git tag message. The mapping is then greppable from tag→plan and plan→tag, both
   immutable in git history; `INDEX.md` remains a convenience mirror, never the source of truth.
3. **Dual-form transition** (D3) — every resolver accepts date-slug **and** Dewey. Dewey is marked
   **deprecated**; its removal is deferred to a follow-on plan gated on Plans 3.6/3.7 landing and the
   filename retrofit completing.
4. **Filename retrofit** (D4) — historical plan **file names** on this branch are renamed to
   date-slugs (dated from each plan's land date), and each is stamped with a `Landed:` header equal
   to its **existing** tag. Tags themselves are never rewritten.

Plan 3.8 was, by construction, the **last plan created under the Dewey scheme** (D6). It was
initially kept as `Plan3.8.md` to serve as a clean boundary marker; it has **since been converted to
a date-slug** (`2026-07-28-date-slug-plan-naming-label-version-binding.md`) when the Dewey scheme was
fully retired, so no plan retains a Dewey name. Its `0.3.8` release tag keeps its original
`plan: Plan3.8` trailer as an immutable historical pointer (the dual-form resolver still resolves the
Dewey label). See D6 for the reversal.

### Delivered vs. deferred

| | Pre-3.8 state | Plan 3.8 end state |
|---|---|---|
| Plan label form | Dewey `PlanN.md` (`3`, `2.2`, `4a`) | + date-slug `YYYY-MM-DD-kebab.md` for new plans; Dewey still resolves (deprecated) |
| Label ↔ version binding | implicit `INDEX.md` row only | + `Landed:` header stamped at land + `plan:` line in annotated tag (bidirectional, immutable) |
| Label/version confusability | shared `X.Y` shape | resolved — label form no longer resembles a semver |
| Resolver / lifecycle scripts | Dewey-only regex | dual-form (date-slug + Dewey), anchored, bats-covered |
| Historical plan filenames | `Plan1.md` … `Plan3.5.md` | renamed to date-slugs (this branch); each stamped `Landed:` = existing tag |
| Dewey support lifetime | permanent | deprecated; removal scheduled for a named follow-on plan |
| Tags `0.1.0`–`0.3.5` | as shipped | **unchanged** (immutable release record) |
| Swift library | as shipped | **unchanged** (no `.swift` touched) |

> The canonical Lens/Prism/Traversal rows of the plan-template Delivered-vs-deferred table are
> intentionally absent: this is a meta/tooling plan with no optic-API deliverables, so the rows track
> tooling capabilities instead. The Decision Log (D1–D6) stands in for a titled "Architectural Notes"
> section, per the plan-create convention for tooling plans (mirroring Plan 3.4).

### Unchanged behaviors

Explicit regression contract — must be identical after this plan:

- Every git tag `0.1.0`–`0.3.5` and all commit history — **unchanged**. No tag is created, moved, or
  rewritten by this plan (the release commit's own tag in Phase 7 excepted).
- All `Sources/`, `Package.swift`, and every `.swift` file — byte-for-byte unchanged; the package
  still builds with zero warnings.
- Every existing Dewey label continues to resolve through the dual-form resolvers — `parse-plan-id.sh
  3.2`, `detect-plan-state.sh 3.5`, etc. still succeed, so any in-flight 3.6/3.7 worktree keeps
  working whenever it lands.
- `gh-pr-merge` / `tag-release.sh` version computation for existing and future tags is unchanged; the
  `plan:` tag line and `Landed:` header are **additive** to the tag message and plan header, never a
  replacement.
- After the Phase 5 retrofit, **no cross-reference dangles**: every link that pointed to a renamed
  `PlanN.md` is updated to its new slug; a repo-wide grep gate enforces this.
- Every existing bats suite still passes; suites are **extended** (new date-slug fixtures) never
  weakened; `enforce-worktree-branch.sh` and all git/PR skills are otherwise unchanged.
- `INDEX.md` rows for already-landed plans keep their version links; only the label column and file
  link change under retrofit.

---

## Non-Goals

- **No tag rewriting.** Tags `0.1.0`–`0.3.5` are the immutable release record; the retrofit touches
  filenames and plan-body headers only.
- No Swift library changes — no edits to `Sources/`, `Package.swift`, or any `.swift` file.
- **Does not remove Dewey support.** Dual-form is delivered here; the *removal* of the Dewey branch is
  a named follow-on plan, gated on 3.6/3.7 landing and the retrofit completing (D3).
- Does not touch Plans 3.6 / 3.7 — neither their content nor their worktrees. The retrofit is scoped
  to plans present on this branch.
- Does not rewrite historical plan **bodies** beyond (a) stamping the `Landed:` header and (b) fixing
  cross-reference links to renamed files. Prose, titles, and `# Plan N` headings are otherwise left
  as the historical record.
- Does not add any non-bash mechanism scripting (bash-only mandate). The slug generator, the
  retrofit mapper, and the size/sort comparators are all bash `.sh`.
- Does not change how the concrete version is computed at land (Plan 3.2's land-time tagger is reused
  as-is; this plan only adds the `plan:`/`Landed:` binding around it).

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Phase 5 renames conflict with in-flight 3.6/3.7 worktrees still referencing `PlanN.md` | Med (High impact) | Retrofit only plans present on **this** branch; rely on git rename detection; a repo-wide cross-ref grep gate (Phase 5 checklist) proves no dangling `Plan*.md` link remains; coordinate so the retrofit lands as its own reviewable commit. |
| Dual-form resolver mis-classifies an input (a Dewey id parsed as a slug or vice-versa) | Med | Anchored, mutually-exclusive regexes (`^[0-9]+(\.[0-9]+)*$` for Dewey vs `^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9-]+$` for slug); bats exercises both forms and the reject path for malformed input. |
| A cross-reference to a renamed file is missed, leaving a dead link | Med | The retrofit mapping is produced by a script (deterministic), and Phase 5 ends with a `grep -rE 'Plan[0-9]' plans/ .claude/` gate that must return only intentional legacy mentions; `markdown-review` link check on changed files. |
| Mixed-form `INDEX.md` ordering (retrofitted slugs + remaining Dewey) sorts wrongly | Low | `plan-index.sh` gains a comparator ordering date-slugs chronologically and Dewey entries by ordinal, interleaved by date where determinable; bats fixture covers the mixed set; edge recorded as OQ2. |
| Malformed `plan:` line or `Landed:` stamp corrupts the annotated tag / plan header | Low | Both are additive and templated; `tag-release.sh` bats asserts the exact multi-line tag message; the `Landed:` stamp is idempotent (re-run leaves one line) and bats-covered. |
| Same-day, same-title plans collide on filename | Low | Title normally disambiguates; a genuine same-day + same-title clash appends a `-2` numeric suffix (D5); the slug generator checks for an existing file and bumps the suffix. |

---

## Global Constraints

- **All scripting code is bash** — the slug generator, retrofit mapper, dual-form resolvers, and
  index comparator are bash `.sh` files (shellcheck-clean, `shfmt`-formatted). No Python/Node/Ruby
  for mechanism.
- **bats** suites for every new or changed script pass; existing suites are extended with date-slug
  and dual-form fixtures, never weakened.
- **Skill/markdown changes** pass `markdown-review`; skill `description:` fields stay WHEN-only,
  third person, ≤ 500 chars.
- **Repeatable-process principle** — every deterministic step (slug construction, retrofit
  name-mapping, index sorting) lives in a script, never in skill or agent prose.
- **No Swift changes** — do not edit `Sources/`, `Package.swift`, or any `.swift` file.
- **Tags are immutable** — no phase creates, deletes, or moves a tag except Phase 7's own release tag
  (assigned by the land-time tagger).
- **Worktree discipline** — `enforce-worktree-branch.sh --preflight --rebase` before any work;
  resolve `.claude/` paths via `git rev-parse --show-toplevel`; stay on the assigned worktree branch.
- **Code-review gate for bash/markdown-only phases** — every phase touches only bash and markdown, so
  `/script-review` (on changed scripts) plus `/markdown-review` (on changed markdown) is the
  intentional code-review gate; the absence of a Swift `/code-review` line is by design.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping & gate | Clean ledger, tag-state guard, 3.6/3.7 in-flight constraint recorded, bash/markdown gate acknowledged |
| 1 | Slug grammar & shared resolver | Date-slug grammar spec + dual-form `parse-plan-id.sh` (+ generator helper) + bats |
| 2 | Creation & index | `plan-create` parse-args emits a date-slug; `plan-template` header (`Release:`/`Landed:`); `plan-index.sh` dual-form add + comparator |
| 3 | Land-time binding | `Landed:` header stamp + `plan:` tag line in `plan-final-tag.sh`/`tag-release.sh`; drop Dewey version-derivation in `plan-implement/parse-args.sh` |
| 4 | Lifecycle resolvers dual-form | `detect-plan-state.sh`, `check-plan-exists.sh`, `phase-ledger` progress path, `plan-log.sh` grep — all dual-form + bats |
| 5 | Historical filename retrofit | Retrofit mapper script; `git mv` this-branch plans → slugs; stamp `Landed:` = existing tag; fix refs + INDEX links; dangling-link grep gate |
| 6 | Exports, Docs, CHANGELOG | Numbering-model rewrite in `PROJECT.md`/`CLAUDE.md`; Dewey deprecation + named removal follow-on; `markdown-review` example; CHANGELOG |
| 7 | Commit & Tag | Release commit + land-time tag (release: patch) |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Plan labels become date-prefixed slugs `YYYY-MM-DD-kebab-title.md` | Post-3.2 the label shares a shape with the semver version; needs ordering + collision-resistance + readability without resembling `X.Y.Z` | (a) UUID; (b) sigil ordinal `P42`; (c) pure slug; (d) date-slug | Date-slug — ordered, collision-resistant, readable, unmistakably not a version (ADR convention) |
| D2 | Bind label↔version bidirectionally at land | The binding is created at land and must be durable + greppable both ways | (a) INDEX row only; (b) `Landed:` header; (c) `plan:` tag line; (d) both b+c | Both: `Landed:` header stamped into the plan + `plan:` line in the annotated tag; plan header + tag are truth, INDEX mirrors |
| D3 | Tooling is dual-form; Dewey deprecated, removal deferred | 3.6/3.7 land under Dewey; historical labels exist; a hard cutover is impossible while any Dewey label is in flight | (a) hard cutover; (b) permanent dual-form; (c) deprecate + scheduled removal | Deprecate + scheduled removal via a named follow-on plan gated on 3.6/3.7 landing + retrofit complete |
| D4 | Retrofit historical plan **filenames**, not tags | Uniform readable labels desired; tags are the immutable release record | (a) no retrofit; (b) rename files + rewrite tags; (c) rename files only | Rename files only (`git mv`), scoped to this branch; stamp each with `Landed:` = its existing tag; tags untouched |
| D5 | Same-day disambiguation by title, `-2` suffix on genuine clash | Two plans can share a creation date | (a) mandatory numeric suffix; (b) title-only; (c) title + suffix-on-collision | Title disambiguates; the generator appends `-2`, `-3`, … only when the target file already exists |
| D6 | Plan 3.8 is the last Dewey-created plan; **initially** kept `Plan3.8.md`, **later converted to a date-slug** | The scheme change needed a clean boundary at first; once Dewey was fully retired the boundary itself was removed | (a) rename 3.8 to a slug immediately; (b) keep 3.8 Dewey as a boundary marker; (c) keep Dewey as boundary, then convert once Dewey is retired | (b) then (c): kept `Plan3.8.md` as the boundary during the transition, then renamed it to a date-slug when no live Dewey reference remained; the immutable `0.3.8` tag retains its `plan: Plan3.8` trailer as a legacy pointer |

### D1 — Date-prefixed slug labels

The label form is `YYYY-MM-DD-<kebab-title>` (lowercase ASCII, hyphen-separated), stored as
`plans/<slug>.md`. The date is the plan's creation date (`date -u +%F`, permitted because
`plan-create` is a normal skill, not a Workflow script). The form was chosen over UUIDs (unordered,
unreadable), sigil ordinals like `P42` (collision-prone under parallel creation), and pure slugs (no
ordering): only the date-slug delivers chronological ordering **and** collision-resistance **and**
readability, while being structurally impossible to confuse with a semver `X.Y.Z`. It matches the
mature ADR filename convention. Labels never interpolate: a split becomes a *new* dated slug with a
`> **Refines:** <label>` header rather than a renumber.

### D2 — Bidirectional label↔version binding, stamped at land

The binding is created at land, so it is recorded where land already writes. `tag-release.sh` gains a
`plan: <label>` line in the annotated tag message (tag→plan); `plan-final-tag.sh` / `gh-pr-merge`
stamp `> **Landed:** X.Y.Z` into the plan file header directly beneath `> **Release:** <kind>`
(plan→tag). Both are immutable post-land. The plan header and the annotated tag are the **source of
truth**; `INDEX.md`'s Version column is a convenience mirror. The `Release:`→`Landed:` header pair
reads as an audit trail: "declared a patch, shipped as `0.3.7`."

### D3 — Dual-form transition, Dewey deprecated

Every resolver accepts both forms via mutually-exclusive anchored regexes. This is mandatory, not
optional: Plans 3.6/3.7 are mid-flight under Dewey and must keep resolving whenever they land, and the
historical corpus is Dewey until Phase 5 renames it. Dewey is marked **deprecated** in `PROJECT.md`
and `CLAUDE.md`. Its *removal* — deleting the Dewey branch from each resolver — is out of scope here
and assigned to a named follow-on plan whose entry condition is: Plans 3.6 and 3.7 have landed **and**
the filename retrofit is complete **and** a grep sweep finds no live Dewey reference.

### D4 — Retrofit filenames only; tags immutable

Historical plan files on this branch are renamed with `git mv` to their date-slug (date = the
creation date of that plan's own version tag, via `git tag --format='%(creatordate:short)'`; title
= the kebabed `# Plan …` H1). Each renamed file is stamped with `> **Landed:** X.Y.Z` equal to its
**existing** tag, so the retrofit *records* the historical binding rather than inventing one. Tags are
never touched — `0.1.0`–`0.3.5` remain exactly as shipped. The rename+stamp mapping is produced by a
deterministic script (Repeatable-process principle), so it is auditable and re-runnable.

### D5 — Same-day disambiguation

The kebab title normally makes same-day plans distinct. The slug generator checks whether
`plans/<slug>.md` already exists and, only on a genuine same-day + same-title collision, appends
`-2` (then `-3`, …). No mandatory ordinal is imposed on the common case.

### D6 — Plan 3.8 is the Dewey boundary marker (later converted)

Plan 3.8 is the plan that *introduces* the slug scheme and therefore the last one created under Dewey.
During the transition it **kept** its `Plan3.8.md` name as a clean boundary marker: while any Dewey
label was still live, keeping the introducing plan Dewey avoided a confusing self-reference, and its
`INDEX.md` row and file link stayed Dewey. Every plan created after it (via the Phase 2 `plan-create`
change) is born a date-slug.

**Post-landing update:** once the Dewey scheme was fully retired (no live Dewey reference remained),
the boundary itself was removed — `Plan3.8.md` was renamed to
`2026-07-28-date-slug-plan-naming-label-version-binding.md` via the same retrofit mapper (which no
longer special-cases 3.8), stamped `Landed: 0.3.8`, and its `INDEX.md` row switched to the slug. The
`0.3.8` release tag is immutable and keeps its original `plan: Plan3.8` trailer as a legacy pointer;
the dual-form resolver still resolves that Dewey label, so the tag→plan binding is not broken, only
historical. This reverses the original "keep Dewey" half of the decision.

---

## Phase 0 — Housekeeping & gate

### Goal

Confirm a clean ledger and tag state, record the 3.6/3.7 in-flight constraint that mandates dual-form,
and note the bash/markdown code-review gate before any edits.

### Prerequisites

Plan 3.5 (Commit & Tag) complete `[x]`; current max tag on this branch `0.3.5`.

### Steps

1. Run `git status` — confirm the working tree is clean except this plan file.
2. Run `git tag --list --sort=-v:refname | head` — record the current max tag (`0.3.5` on this
   branch). This plan does **not** hard-depend on any specific newer tag; it records the value so
   Phase 7's land-time computation is understood.
3. Record the **in-flight constraint**: Plans 3.6 and 3.7 exist in other worktrees under Dewey and
   will land as `PlanN.md`. This is the reason dual-form (D3) is mandatory and the reason the Phase 5
   retrofit is scoped to plans present on this branch only. Note it in the phase ledger.
4. List open git-bug issues (`git bug bug status:open`) — confirm no conflicting bug against plan
   naming / numbering.
5. Note in the phase ledger that all Plan 3.8 phases use `/script-review` + `/markdown-review` as
   their code-review gate (no Swift).

### Checklist

- [x] Working tree clean (except `plans/Plan3.8.md`)
- [x] Current max tag recorded (`0.3.5`); no hard tag dependency asserted
- [x] 3.6/3.7 in-flight constraint recorded in the ledger (mandates dual-form; scopes retrofit)
- [x] No conflicting open git-bug against plan naming/numbering
- [x] Ledger notes the bash/markdown gate for this plan

---

## Phase 1 — Slug grammar & shared resolver

### Goal

Define the date-slug grammar and make the shared plan-id resolver dual-form, so every downstream
consumer (Phases 2–5) resolves either label form through one place.

### Interfaces

- **Consumes:** `.claude/scripts/parse-plan-id.sh` (current Dewey-only resolver); `.claude/PROJECT.md`
  numbering section (grammar reference).
- **Produces:** a documented slug grammar `^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9-]+$`; a dual-form
  `parse-plan-id.sh` that resolves a Dewey id → bare `PlanN.md` **or** a slug → bare `<slug>.md`
  (no `plans/` prefix — the current `PLAN_FILE=` contract that callers prefix themselves),
  rejecting malformed input; a small `slugify` helper (kebab a title); a `tests/` bats suite.

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Extend `parse-plan-id.sh` to branch on two anchored, mutually-exclusive regexes:
   - Dewey: `^[0-9]+(\.[0-9]+)*$` → `PLAN_FILE="Plan${PLAN}.md"` (existing behavior).
   - Slug: `^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9-]+$` → `PLAN_FILE="${PLAN}.md"`.
   - Neither → the existing usage error (exit 1).
   Preserve the current output contract exactly: `PLAN_FILE` is the **bare** filename (no
   `plans/` prefix), since both consumers — `plan-final-tag.sh` (`$REPO/plans/$plan_file_name`)
   and `plan-review/SKILL.md` (`$REPO/plans/$PLAN_FILE`) — prepend `plans/` themselves. Emitting
   a prefixed value would double-prefix to `plans/plans/…` and break them.
2. Add a `slugify` helper (a function or a `--slugify` mode) that lowercases a title, replaces
   non-alphanumerics with single hyphens, and trims leading/trailing hyphens — the deterministic
   title→kebab rule reused by the generator (Phase 2) and the retrofit mapper (Phase 5).
3. Add a `tests/parse-plan-id.bats` suite: Dewey forms (`3`, `2.2`, `3.5`) resolve as before;
   slug forms (`2026-07-27-affine-traversal`) resolve to `plans/<slug>.md`; malformed inputs (`3.x`,
   `2026-7-1-x`, `Plan3`) are rejected; `slugify` cases (spaces, punctuation, mixed case) are exact.

### Checklist

- [x] Dual-form resolution + malformed-input reject + deterministic `slugify` — **Verified by:** `tests/parse-plan-id.bats` (Dewey/slug forms, reject path, exact slugify cases; suite passes)
- [x] Output contract (`PLAN=` / `PLAN_FILE=`) unchanged for Dewey inputs
- [x] `shellcheck` clean; `shfmt` applied
- [x] `script-review` on changed scripts; `markdown-review` on any changed markdown; findings fixed

---

## Phase 2 — Creation & index

### Goal

Make `plan-create` mint a date-slug label, update the plan template header to the `Release:`/`Landed:`
model, and teach `plan-index.sh` to add and order both label forms.

### Interfaces

- **Consumes:** `.claude/skills/plan-create/scripts/parse-args.sh`;
  `.claude/skills/plan-create/references/plan-template.md`;
  `.claude/skills/plan-archive/scripts/plan-index.sh` + `tests/plan-index.bats`; the Phase 1
  `slugify` helper.
- **Produces:** a `plan-create` argument path that emits `PLAN=<date-slug>` / `FILE=plans/<slug>.md`
  (with same-day `-2` collision handling, D5); a plan-template header carrying `> **Release:**` and a
  `> **Landed:** <assigned at land>` placeholder (replacing the stale `Version target:` / `Depends
  on:` lines); a dual-form `plan-index.sh` add + comparator.

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Update `plan-create/scripts/parse-args.sh`: accept a title (not a Dewey number) for a new plan,
   build the slug as `$(date -u +%F)-$(slugify "$title")`, bump a `-N` suffix if `plans/<slug>.md`
   already exists (D5), and emit the existing variable contract (`PLAN`, `PLAN_DIR`, `FILE`,
   `RELEASE`, `DESCRIPTION`). Keep accepting a Dewey id for back-compat (dual-form invocation).
   Update the `plan-create` SKILL invocation prose accordingly.
2. Update `plan-template.md`'s header block: replace `> **Version target:** 0.N.0` and
   `> **Depends on:** 0.(N-1).0` with `> **Release:** <kind>` and a
   `> **Landed:** _assigned at land_` placeholder that Phase 3's stamp fills. (This also fixes the
   pre-3.2 staleness noted in the session.)
3. Update `plan-index.sh`: `add` accepts a date-slug id and writes the row link as
   `[<slug>](<slug>.md)`; the sort comparator orders date-slugs chronologically and Dewey entries by
   their existing ordinal, interleaving by date where determinable (see OQ2). Keep the `--release`
   and pending-version behavior from Plan 3.2 unchanged.
4. Extend `tests/plan-index.bats` with a mixed-form fixture (date-slugs + residual Dewey) asserting
   the intended order and the slug link format.

### Checklist

- [x] `plan-create` emits a date-slug label + `plans/<slug>.md`; same-day `-2` collision handled
- [x] Dewey invocation still accepted (dual-form) for back-compat
- [x] `plan-template.md` header uses `Release:` + `Landed:` placeholder; stale lines removed
- [x] `plan-index.sh` adds slug rows, orders mixed-form entries, keeps `--release`/pending behavior — **Verified by:** `tests/plan-index.bats` (mixed-form fixture)
- [x] `shellcheck` clean; `shfmt` applied
- [x] `script-review` + `markdown-review` on changed files; findings fixed

---

## Phase 3 — Land-time binding

### Goal

Stamp the label↔version binding at land: a `plan: <label>` line in the annotated tag and a
`> **Landed:** X.Y.Z` header in the plan file; retire the now-redundant Dewey version-derivation.

### Interfaces

- **Consumes:** `.claude/skills/gh-pr-merge/scripts/tag-release.sh` (annotated-tag message builder);
  `.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh` (plan-file + title parser);
  `.claude/skills/plan-implement/scripts/parse-args.sh` (Dewey version derivation); the
  `tests/tag-release.bats` and `plan-final-tag.sh` bats suites.
- **Produces:** a `--plan-label` input threaded into `tag-release.sh` that appends `plan: <label>` to
  the tag message; a `Landed:` stamp step (idempotent) applied to the plan file at land; removal of
  the Dewey `→ 0.N.M` derivation from `plan-implement/parse-args.sh` (version comes from the land-time
  tagger, Plan 3.2); dual-form title/label parsing in `plan-final-tag.sh`.

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Thread the plan **label** to `tag-release.sh` (new `--plan-label`) and build a multi-line annotated
   message:

   ```text
   Plan <label> complete — <summary>

   plan: <label>
   ```

   Assert the exact message in `tests/tag-release.bats`.
2. Add a `Landed:` stamp: after the version is computed, write/replace `> **Landed:** X.Y.Z`
   immediately beneath the plan file's `> **Release:** <kind>` line. Make it **idempotent** (a re-run
   leaves exactly one `Landed:` line). Cover in `plan-final-tag.sh` bats.
3. Update `plan-final-tag.sh` to parse both Dewey and slug labels out of the PR title and to resolve
   the plan file via the Phase 1 dual-form resolver.
4. Remove the Dewey version-derivation branch from `plan-implement/scripts/parse-args.sh` (letter →
   `0.N.{1,2}`, decimal → `0.N.M`): it is dead under the land-time model and would mis-handle slugs.
   Confirm no caller depends on the removed `VERSION` output; update or drop it. Concretely,
   `plan-implement/SKILL.md` uses `$VERSION` (tag-name doc and the `releases/tag/$VERSION` URL) —
   rewire those to the land-time-computed tag so the release-tag URL does not silently break.

### Checklist

- [x] `tag-release.sh` appends `plan: <label>` — **Verified by:** `tests/tag-release.bats` (exact message asserted)
- [x] `Landed:` header stamped at land, idempotently — **Verified by:** `plan-final-tag.sh` bats
- [x] `plan-final-tag.sh` parses + resolves both label forms
- [x] Dewey version-derivation removed from `plan-implement/parse-args.sh`; no caller breaks
- [x] `shellcheck` clean; `shfmt` applied
- [x] `script-review` + `markdown-review` on changed files; findings fixed

---

## Phase 4 — Lifecycle resolvers dual-form

### Goal

Make every remaining plan-file consumer accept both label forms, so state detection, existence
checks, the progress ledger, and the commit-log append all work on slugs and Dewey alike.

### Interfaces

- **Consumes:** `.claude/skills/plan-lifecycle/scripts/detect-plan-state.sh` (+ its bats);
  `.claude/skills/verify/scripts/check-plan-exists.sh`; `.claude/skills/phase-ledger/SKILL.md`
  (`.claude/progress/PlanN.md` path); `.claude/skills/plan-archive/scripts/plan-log.sh` (+ its bats);
  the Phase 1 resolver.
- **Produces:** dual-form file resolution in `detect-plan-state.sh` and `check-plan-exists.sh`; a
  slug-aware progress-ledger path (`.claude/progress/<slug>.md` for new plans, `PlanN.md` preserved
  for existing); a dual-form commit grep in `plan-log.sh`; extended bats.

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Route `detect-plan-state.sh` and `check-plan-exists.sh` through the Phase 1 resolver (or apply the
   same dual-form regex) so a slug or Dewey id maps to the right `plans/*.md`. Preserve their existing
   state/OK outputs.
2. Update `phase-ledger`: the ledger filename derives from the plan label, so a slug plan gets
   `.claude/progress/<slug>.md` while existing `PlanN.md` ledgers keep resolving. Update the SKILL
   prose and any `PlanN` example.
3. Update `plan-log.sh` to grep commit subjects for both `Plan <Dewey> ·` and `<slug> ·` forms when
   assembling the implementation-history block.
4. Extend `detect-plan-state.bats` and `plan-log.bats` with date-slug fixtures alongside the existing
   Dewey ones.

### Checklist

- [x] `detect-plan-state.sh` + `check-plan-exists.sh` resolve both forms, outputs unchanged in shape — **Verified by:** `detect-plan-state.bats` (slug fixtures)
- [x] `phase-ledger` progress path is label-derived; existing `PlanN.md` ledgers still resolve
- [x] `plan-log.sh` greps both commit-subject forms — **Verified by:** `plan-log.bats` (slug fixtures)
- [x] `shellcheck` clean; `shfmt` applied
- [x] `script-review` + `markdown-review` on changed files; findings fixed

---

## Phase 5 — Historical filename retrofit

### Goal

Rename the historical plan **files** on this branch to date-slugs, stamp each with its historical
`Landed:` version, and repair every cross-reference — with a gate proving nothing dangles. Tags are
untouched.

### Interfaces

- **Consumes:** all `plans/Plan*.md` present on this branch; their corresponding version tags
  (`git tag`, `creatordate`); every file that links to a `PlanN.md` (`plans/INDEX.md`, plan bodies,
  `.claude/` references); the Phase 1 `slugify` helper.
- **Produces:** a `retrofit-plan-names.sh` mapper (deterministic `PlanN.md → YYYY-MM-DD-<title>.md`
  from the H1 + tag date) with bats; the `git mv` renames; a `> **Landed:** X.Y.Z` stamp in each
  renamed file; updated `INDEX.md` rows and cross-reference links; a dangling-link grep gate.

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Write `retrofit-plan-names.sh`: for each `plans/Plan*.md` present, derive the slug from
   `slugify(<H1 title>)` prefixed by the creation date of that plan's version tag
   (`git tag --list --format='%(refname:short) %(creatordate:short)'`), and emit a review-ready
   `old → new` mapping (dry-run by default; `--apply` performs `git mv`). Cover the mapping in bats
   against fixtures.
2. Review the dry-run mapping, then `--apply` the renames (scoped to plans present on **this** branch;
   do **not** touch 3.6/3.7). Stamp each renamed file with `> **Landed:** X.Y.Z` equal to its existing
   tag, beneath its `# Plan …` header / `Release:` line.
3. Update `plans/INDEX.md` rows to the new slug labels + file links (Version column unchanged — the
   existing tag link stays). Rewrite cross-reference links elsewhere (`.claude/` references, plan
   bodies) from `PlanN.md` to the new slug.
4. Run the dangling-reference gate: `grep -rE 'Plan[0-9][0-9.]*\.md' plans/ .claude/` must return only
   intentional legacy mentions (e.g. deprecation prose, this plan's own `Plan3.8.md`); fix any live
   link. Run `markdown-review` link checking on changed markdown.

### Checklist

- [x] `retrofit-plan-names.sh` produces a deterministic dry-run mapping — **Verified by:** `tests/retrofit-plan-names.bats`
- [x] Renames applied via `git mv`, scoped to landed this-branch plans (3.6/3.7 now landed and in scope; only `Plan3.8.md` boundary kept Dewey)
- [x] Each renamed file stamped `Landed:` = its existing tag; tags themselves unchanged
- [x] `INDEX.md` rows + all cross-reference links updated to slugs
- [x] Dangling-link grep gate returns only intentional legacy mentions
- [x] `shellcheck` clean; `shfmt` applied; `script-review` + `markdown-review`; findings fixed

---

## Phase 6 — Exports, Docs, CHANGELOG

### Goal

Rewrite the numbering model in the standing docs, mark Dewey deprecated with a named removal
follow-on, refresh examples, and record the CHANGELOG.

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. Rewrite the **Plan and Phase Numbering** section of `.claude/PROJECT.md`: describe the date-slug
   label form and grammar; document the `Release:`→`Landed:` binding and the `plan:` tag line as the
   source of truth (INDEX mirrors); mark the Dewey form **deprecated** (still resolves via dual-form);
   name the follow-on **Dewey-removal** plan and its entry condition (3.6/3.7 landed + retrofit
   complete + no live Dewey reference).
2. Update `CLAUDE.md`'s "Plan and phase numbering" paragraph to point at the new model in one or two
   lines (keep it a lean map; full model lives in `PROJECT.md`). Note Plan 3.8 as the Dewey boundary.
   Sweep the remaining stale `PlanN.md` mentions in `CLAUDE.md` (the `/plan-review before starting a
   new PlanN.md` line and the `plans/PlanN.md` file-location line) so no live reference contradicts
   the date-slug model.
3. Update the `markdown-review` example that references `plans/Plan3.md` to a date-slug example.
4. Add a CHANGELOG entry per phase completed in this plan; update the Evolution series progress table.

### Checklist

- [x] `PROJECT.md` numbering section rewritten: slug form + grammar + binding + Dewey-deprecation + named follow-on
- [x] `CLAUDE.md` numbering paragraph updated (lean; points at `PROJECT.md`); 3.8 boundary noted
- [x] `markdown-review` example updated to a date-slug
- [x] CHANGELOG entries added for all phases; Evolution table updated
- [x] Stale plan references removed from `CLAUDE.md` (the two `PlanN.md` mentions swept to the slug model)
- [x] Stale skill references removed from `CLAUDE.md` — **N/A** (this plan renames no skills; `/context-review` would catch any)
- [x] `/context-review` run with all Must-fix items resolved (CLAUDE.md is edited in Step 2)
- [x] Key reference documents in the CLAUDE.md overview table updated — **N/A** (no Swift API changed; overview-table rows unaffected)
- [x] All new public symbols have doc comments — **N/A** (no Swift; plan adds no public symbols)
- [x] New skills created (invoked `skill-creator`) — **N/A** (this plan edits existing skills/scripts, creates none)
- [x] `markdown-review` run on all changed markdown; findings fixed

---

## Phase 7 — Commit & Tag

### Goal

Create the release commit; the concrete version is computed at land from the declared release kind
(`patch`) on top of origin's current max tag (Plan 3.2 land-time versioning). This plan's own tag
carries the new `plan:` line (dogfooding Phase 3).

### Prerequisites

Phase 6 checklist all `[x]`.

### Steps

1. `git status` — confirm the working tree is clean.
2. Stage any files not yet committed.
3. Commit with message:

   ```text
   Plan 3.8 · Phase 7 — Commit & Tag

   Introduce date-slug plan naming (YYYY-MM-DD-kebab-title) decoupled in form from the
   semver version, with a bidirectional label↔version binding (a Landed: header stamped at
   land plus a plan: line in the annotated tag). Resolvers are dual-form (date-slug + Dewey,
   Dewey deprecated); historical plan filenames on this branch are retrofitted to slugs with
   tags left immutable. No Swift changes.

   Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>
   ```

4. The land-time tagger assigns the concrete version from the declared release kind (`patch`) on top
   of origin's max tag, tagged on the master merge commit (per `gh-pr-merge`), with the `plan:
   Plan3.8` line in the annotated message (D6: this plan keeps its Dewey label).

### Checklist

- [x] Working tree clean
- [x] Commit created with correct message format
- [x] Release kind (`patch`) recorded (in the header); land-time tag computed from origin max tag **at land** (orchestrating workflow)
- [x] Annotated tag carries the `plan: Plan3.8` line (dogfoods Phase 3) — **assigned at land** by `gh-pr-merge` on the master merge commit
- [x] `git describe --tags HEAD` == the assigned version — **verified after land** (post-merge, per the deferred Step 14)

---

## Open Questions

- **OQ1 — Retrofit timing vs. 3.6/3.7.** The Phase 5 retrofit renames this-branch plan files while
  3.6/3.7 are in flight elsewhere under Dewey. Resolved for this plan: retrofit only plans present on
  this branch and rely on rename detection + the dangling-link gate. Open sub-question: should the
  retrofit commit be held to land *after* 3.6/3.7 to minimize rename/merge churn, even though the
  scheme + dual-form tooling land now? Coordinate landing order at land time.
- **OQ2 — Mixed-form INDEX ordering.** After retrofit, `INDEX.md` holds retrofitted slugs plus any
  residual Dewey rows (3.6/3.7/3.8 until they land or, for 3.8, permanently). The comparator orders
  slugs by date and Dewey by ordinal; the exact interleaving of a Dewey row with no derivable date is
  a judgment call. Revisit if the ordering reads wrong in practice; a `Created:`/`Landed:` date column
  could make the sort total.
- **OQ3 — Dewey-removal trigger.** The follow-on removal plan's entry condition is "3.6/3.7 landed +
  retrofit complete + no live Dewey reference." Open sub-question: encode that condition as a script
  gate (`grep` for live Dewey references returning empty) so the follow-on can assert readiness
  deterministically rather than by inspection.

---

## Implementation History

- `8cf99dc` Plan 3.8 — register reviewed plan (plan-review passed)
- `758e3a0` Plan 3.8 · Phase 0 — Housekeeping & gate
- `fa2e5e1` Plan 3.8 · Phase 1 — Slug grammar & shared resolver
- `f602af2` Plan 3.8 · Phase 2 — Creation & index
- `4eced69` Plan 3.8 · Phase 3 — Land-time binding
- `d86b8aa` Plan 3.8 · Phase 4 — Lifecycle resolvers dual-form
- `fa8945d` Plan 3.8 · Phase 4 — fix plan-log.sh cross-plan grep anchoring
- `6aef0a0` Plan 3.8 · Phase 5 — Historical filename retrofit
- `08a48ec` Plan 3.8 · Phase 6 — Exports, Docs, CHANGELOG
- `89a552d` Plan 3.8 · Phase 7 — Commit & Tag
- `fcbf38d` Plan 3.8 · Phase 4 — align plan-index.sh to live 5-column INDEX schema
