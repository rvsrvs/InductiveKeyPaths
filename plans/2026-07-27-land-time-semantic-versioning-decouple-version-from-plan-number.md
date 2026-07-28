# Plan 3.2 — Land-Time Semantic Versioning: Decouple Version from Plan Number

> **Version target:** `0.3.2` *(legacy scheme — this is the **last** plan tagged by deriving the version from its plan number; Plan 4+ use the land-time machinery this plan builds)*
> **Depends on:** `0.3.0`
> **Release kind (this plan):** legacy — no `Release:` header, so `plan-final-tag.sh` falls back to the derive-from-number path (see D3)

---

## Overview

Today a plan's version tag is a pure function of its Dewey plan number, computed at
*creation* time and re-derived identically at *land* time (`Plan N → 0.N.0`). That identity
couples three unrelated concerns — the plan's **name**, its **release magnitude**, and the
**Vision.md tier** it implements — into a single number. It makes parallel plans across
worktrees impossible to version correctly (their tags are frozen at creation, pre-committing a
landing order), and it gives the bump magnitude no semantic meaning.

This plan **decouples the plan identifier from the version**. Plan IDs stay Dewey-decimal
*labels* (`Plan4.md`, `Plan2.2.md`, `Plan4a.md`); interpolation is preserved. A plan instead
declares a **release kind** (`major | minor | patch`) at creation, and the concrete version is
**computed at land time** from origin's current maximum semver tag plus that bump kind. Full
standard semver applies: the first `major`-declared plan cuts `1.0.0`. Because the version is
read-then-bumped against live tag state — with a push-collision retry loop — two plans developed
in parallel worktrees land correctly regardless of merge order.

### Versioning mechanism: before vs. after

| Concern | Current (≤ Plan 3.2) | After (Plan 4+) |
|---|---|---|
| Version source | Derived from plan number at creation (`parse-args.sh`) and re-derived at land (`plan-final-tag.sh`) | Declared bump kind at creation; concrete version computed at land from max tag |
| Plan ID ↔ version | Bijective (`0.N.M ↔ N.M`), inverted by `tag_to_plan_id` | Independent — plan ID is a label; version is data stored on `complete` |
| Bump magnitude | Meaningless (always mirrors plan number) | Semantic — `major`/`minor`/`patch` chosen per plan |
| Parallel plans | Tags frozen at creation → forced landing order | Race-correct — read-then-bump against live tags, retry on collision |
| Vision-tier coupling | `0.N.0` mirrors Vision roadmap tier | Severed — versions are semver, tiers are documentation |

### Unchanged behaviors

Explicit regression contract — these must behave identically after this plan:

- **Plan-final phase detection** in `plan-final-tag.sh` (parse `Plan M · Phase N — <Title>`,
  find `MAX_PHASE`, compute `IS_PLAN_FINAL`) is untouched.
- **PR title format** `Plan M · Phase N — <Title>` (middle dot U+00B7, em dash U+2014).
- **Dewey plan-id parsing and filenames** (`Plan3.md`, `Plan2.2.md`, `Plan4a.md`) via
  `parse-args.sh` and `parse-plan-id.sh` — only the `VERSION=` *output* of `parse-args.sh` is
  removed; `PLAN`/`FILE`/`PLAN_DIR` are unchanged.
- **Existing tags** `0.1.0`–`0.3.0` and every historical `plans/INDEX.md` row keep their
  already-assigned versions — no back-migration.
- **`phase-implement` / `phase-review` / `phase-ledger`** behavior.
- **The Swift library** — no file under `Sources/`, no `Package.swift` change.

---

## Non-Goals

- Does **not** cut `1.0.0` now. `major` is *supported*; whether/when to declare it is a future
  plan's decision.
- Does **not** rename existing plan files or re-version already-landed plans.
- Does **not** switch plan IDs to monotonic integers — Dewey labels are retained.
- Does **not** build a server-side / CI lock for the tag race — correctness rests on git's
  atomic `push origin <tag>` rejection plus a client-side retry loop.
- Does **not** touch the Swift optics library, `Sources/`, or `Package.swift`.
- Does **not** change how phases (as opposed to plans) are numbered.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Tag race — two plan-final merges compute the same next version | Med | `git push origin <tag>` is atomic and rejects a duplicate; `tag-release.sh` catches the rejection, deletes the local tag, re-fetches, recomputes, and retries (bounded). |
| Version derivation becomes state-dependent → hard to unit-test | Med | `next-version.sh` accepts `--current X.Y.Z` to inject the "max tag" so bats tests are deterministic; git is only consulted when `--current` is absent. |
| Release kind lost between creation and land | Low | The kind is authoritative in the **plan file header** (`> **Release:** <kind>`), which rides in the squash merge; `plans/INDEX.md` only mirrors it. `plan-final-tag.sh` reads the header at land. |
| Bootstrapping — the new land path is untested against a real merge until Plan 4 | Low | Full bats coverage of `next-version.sh` + `tag-release.sh` (mocked push) in this plan; Plan 4 is the first live exercise, by design (D3). |
| Legacy plans (no `Release:` header) mis-tagged after the cutover | Low | `plan-final-tag.sh` falls back to the legacy derive-from-number path when no `Release:` header is present (D3), so Plan 3.2 and any in-flight legacy plan land unchanged. |

---

## Global Constraints

- **Shell scripts** pass `shellcheck` with zero findings and are formatted with `shfmt`.
- **bats** suites for every changed script pass (`next-version.bats`, `tag-release.bats`,
  `parse-args.bats`, `plan-index.bats`, `plan-final-tag.bats`).
- **Skill/markdown changes** pass `markdown-review`; skill descriptions stay WHEN-only, third
  person, ≤ 500 chars (verified by `/context-review` in the Docs phase).
- **Repeatable-process principle** — every deterministic step (compute next version, tag +
  push + retry) lives in a script, never in skill prose.
- **No Swift changes** — do not edit `Sources/`, `Package.swift`, or any `.swift` file. The
  package must still build unchanged.
- **Worktree discipline** — `enforce-worktree-branch.sh --preflight --rebase` before any work.
- **Code-review gate for bash-only phases** — Phases 1 and 3 touch no Swift, so `/script-review`
  (plus `markdown-review` on any changed markdown) is their intentional code-review gate; the
  absence of a Swift `/code-review` line in those phases is by design, not an omission.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | Clean tree; confirm `0.3.0` is current max tag; note no back-migration of historical rows |
| 1 | Version algebra | `next-version.sh --bump <kind> [--current X.Y.Z]` + bats (MVP) |
| 2 | Release kind at creation | `parse-args.sh --release`, drop `VERSION=`; `plan-create` interview + plan-header schema |
| 3 | INDEX schema | `plan-index.sh` pending-version + release column; delete `tag_to_plan_id`; fix `repair`/`check` |
| 4 | Land-time wiring | `tag-release.sh` (compute+tag+push+retry); `plan-final-tag.sh` release-kind path + legacy fallback; `gh-pr-merge` Step 6 |
| 5 | Exports, Docs, CHANGELOG | `.claude/PROJECT.md`, `CLAUDE.md`, `CHANGELOG.md`; skill bodies; `/context-review` |
| 6 | Commit & Tag | `0.3.2` annotated tag via the legacy path (D3) |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Version computed at land, not creation | Parallel worktree plans need race-correct versions | (a) keep derive-from-number; (b) compute at land from max tag + declared bump | (b) — `next-version.sh` reads max tag, applies declared bump |
| D2 | Release kind's source of truth = plan-file header | The kind must survive from creation to land across worktrees | (a) INDEX.md only; (b) plan header only; (c) both, header authoritative | (c) — header authoritative (rides the squash), INDEX mirrors it |
| D3 | Legacy fallback + this plan lands old-scheme (`0.3.2`) | Bootstrapping: the plan changes the machinery that tags it | (a) self-host `0.3.1`; (b) legacy path for this plan, new path for Plan 4+ | (b) — no `Release:` header ⇒ `plan-final-tag.sh` derives `0.3.2`; header present ⇒ land-time path |
| D4 | Plan IDs stay Dewey labels; full standard semver | Decoupling could also change ID form and pre-1.0 major semantics | (a) monotonic IDs; (b) pre-1.0 "minor = breaking"; (c) Dewey + literal major→1.0.0 | (c) — least churn; `major` honored literally |

### D1 — Version computed at land, not creation

`next-version.sh` fetches tags, selects the maximum `X.Y.Z` by `sort -V`, and applies the bump.
Because it reads live state, whichever plan-final merge runs first bumps from the then-current
max; the next merge re-reads the new max and bumps again. No version is reserved at creation, so
no landing order is pre-committed.

```bash
# max tag 0.3.0, plan declared minor  → 0.4.0
next-version.sh --bump minor            # VERSION_TAG=0.4.0
next-version.sh --bump patch            # VERSION_TAG=0.3.1
next-version.sh --bump major            # VERSION_TAG=1.0.0
# deterministic for tests — inject the max:
next-version.sh --bump minor --current 0.4.0   # VERSION_TAG=0.5.0
```

### D2 — Release kind's source of truth is the plan-file header

Each new plan header carries a single greppable line (shown here with a `<kind>`
placeholder — a real plan substitutes `major`, `minor`, or `patch`; this plan file
carries no such line so the legacy path applies per D3):

```markdown
> **Release:** <kind>
> **Landed:** 0.3.2
```

`plan-create` writes it; `plan-final-tag.sh` reads it at land. `plans/INDEX.md` mirrors the kind
for at-a-glance status but is never the authority — the header travels inside the squash-merged
plan file, so the land-time tagger always sees the kind the author chose.

### D3 — Legacy fallback; Plan 3.2 lands under the old scheme

`plan-final-tag.sh` branches on the presence of the `Release:` header:

```text
Release: header present  → land-time path: read <kind>, call tag-release.sh (D1)
Release: header absent    → legacy path: derive_version_tag(plan-id)  = 0.N.M
```

Plan 3.2 deliberately omits the `Release:` header, so it lands as `0.3.2` via the legacy path —
nothing new runs during its own merge. Plan 4 is the first plan to carry a `Release:` header and
thus the first live exercise of the land-time path. The legacy branch is retained (not deleted)
so any in-flight legacy plan lands unchanged.

### D4 — Dewey labels retained; standard semver with literal `major`

Plan IDs remain Dewey-decimal labels used only for filenames and cross-references; interpolation
(`2.2`, `4a`) is preserved. Versions follow standard semver with no pre-1.0 special-casing:
`major` → `(X+1).0.0`, `minor` → `X.(Y+1).0`, `patch` → `X.Y.(Z+1)`. The first plan to declare
`major` therefore cuts `1.0.0`.

---

## Phase 0 — Housekeeping

### Goal

Confirm a clean starting state and record that historical `INDEX.md` rows and tags are frozen.

### Prerequisites

Plan 3 Phase 6 (Commit & Tag) complete `[x]`; `0.3.0` tag on origin.

### Steps

1. Run `git status` — working tree must be clean (aside from this plan file).
2. Confirm the current max semver tag is `0.3.0`:

   ```bash
   git tag | grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -1   # expect 0.3.0
   ```

3. Confirm `plans/INDEX.md` marks Plans 1–3 (and interpolations) complete with their tags — no
   drift. Do **not** modify historical rows; they keep their assigned versions (no back-migration).

### Checklist

- [x] Working tree clean (except `plans/Plan3.2.md`)
- [x] Current max tag confirmed `0.3.0`
- [x] `plans/INDEX.md` historical rows verified consistent; none modified

---

## Phase 1 — Version algebra (`next-version.sh`)

### Goal

Provide a pure, unit-testable command that computes the next semver tag from a declared bump
kind and the current maximum tag.

### Interfaces

- **Consumes:** git tag state (or an injected `--current X.Y.Z`).
- **Produces:** `.claude/skills/gh-pr-merge/scripts/next-version.sh`, emitting `VERSION_TAG=X.Y.Z`
  on stdout; consumed by `tag-release.sh` (Phase 4).

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Write `next-version.sh`:

   ```bash
   #!/usr/bin/env bash
   set -euo pipefail
   # next-version.sh — compute the next semver tag from the current max tag + a bump kind.
   # Usage: next-version.sh --bump major|minor|patch [--current X.Y.Z]
   #   --current  override the detected max tag (deterministic for tests).
   # Output (stdout): VERSION_TAG=X.Y.Z   Exit: 0 ok, 1 bad args / bad version.

   BUMP=""; CURRENT=""
   while [[ $# -gt 0 ]]; do
       case "$1" in
           --bump)    BUMP="${2:-}"; shift 2 ;;
           --current) CURRENT="${2:-}"; shift 2 ;;
           *) echo "Error: unknown argument '$1'" >&2; exit 1 ;;
       esac
   done

   case "$BUMP" in
       major|minor|patch) ;;
       *) echo "Error: --bump must be major|minor|patch" >&2; exit 1 ;;
   esac

   if [[ -z "$CURRENT" ]]; then
       git fetch --tags --quiet 2>/dev/null || true
       CURRENT="$(git tag | grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -1)"
       [[ -z "$CURRENT" ]] && CURRENT="0.0.0"
   fi

   [[ "$CURRENT" =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)$ ]] || {
       echo "Error: unparseable current version '$CURRENT'" >&2; exit 1; }
   MAJ="${BASH_REMATCH[1]}"; MIN="${BASH_REMATCH[2]}"; PAT="${BASH_REMATCH[3]}"

   case "$BUMP" in
       major) MAJ=$((MAJ + 1)); MIN=0; PAT=0 ;;
       minor) MIN=$((MIN + 1)); PAT=0 ;;
       patch) PAT=$((PAT + 1)) ;;
   esac

   echo "VERSION_TAG=${MAJ}.${MIN}.${PAT}"
   ```

2. `chmod +x` the script.
3. Write `next-version.bats` covering: `--current 0.3.0 --bump minor → 0.4.0`; `patch → 0.3.1`;
   `major → 1.0.0`; empty-tag base `--current` absent path (mock or skip git); invalid `--bump`
   exits 1; unparseable `--current` exits 1; carry cases (`0.9.0 --bump minor → 0.10.0`).

### Checklist

- [x] `next-version.sh` created and executable
- [x] `--current` injection path deterministic (no git needed)
- [x] `major`/`minor`/`patch` bumps all verified, including `0.3.0 --bump major → 1.0.0`
- [x] Invalid `--bump` and unparseable `--current` exit non-zero with a message
- [x] `next-version.bats` passes
- [x] `shellcheck` clean; `shfmt` applied
- [x] `script-review` skill run; findings fixed

---

## Phase 2 — Release kind at creation (`parse-args.sh` + `plan-create`)

### Goal

Let a plan declare its release kind at creation and drop the derived version from the creation
path.

### Interfaces

- **Consumes:** `next-version.sh` semantics (kinds `major|minor|patch`).
- **Produces:** `parse-args.sh` emitting `RELEASE=<kind>` and no longer emitting `VERSION=`;
  a plan-header line `> **Release:** <kind>`; `plan-create` SKILL wiring.

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Edit `.claude/skills/plan-create/scripts/parse-args.sh`:
   - Accept an optional `--release major|minor|patch` (default `minor`); validate it.
   - **Remove** the `VERSION=` computation and output line; keep `PLAN`, `PLAN_DIR`, `FILE`,
     `DESCRIPTION`; add `RELEASE=<kind>`.
   - Update the header comment block (drop the `→ 0.N.M` version examples; document `--release`).
2. Update `.claude/skills/plan-create/SKILL.md`:
   - Invocation line gains `[--release major|minor|patch]` (default `minor`).
   - The arg-parsing snippet reflects `RELEASE=` output, not `VERSION=`.
   - The interview asks the release kind. Provisionally **Group C**, but release kind reads as a
     versioning/architectural decision (existing Group B) rather than phase structure (Group C) —
     confirm the intended group against the current `plan-create/SKILL.md` grouping at implementation.
   - **Step 4** writes the header line `> **Release:** <RELEASE>` into the new plan (define this
     as the canonical, greppable location per D2). The `Version target` line becomes
     `assigned at land (release: <kind>)`.
   - **Step 5** registers with the release kind, not a concrete version. *Forward reference:*
     the `add <id> <title> --release <kind>` form this prose targets is produced in Phase 3
     (current signature is `add <id> <title> <version>`); the SKILL prose written here is
     resolved when Phase 3 lands that contract. Wire it as `--release <kind>` now and treat the
     Phase 2 → Phase 3 gap as intentional.
3. Update the parse-args bats suite (per current layout, `plan-archive/tests/parse-args.bats`;
   confirm path at implementation): default `--release` is `minor`; explicit kinds parse; invalid
   kind exits 1; `PLAN`/`FILE` still emitted; `VERSION=` no longer emitted.

### Checklist

- [x] `parse-args.sh` accepts `--release` (default `minor`), validates, emits `RELEASE=`
- [x] `parse-args.sh` no longer emits `VERSION=`; `PLAN`/`FILE`/`PLAN_DIR`/`DESCRIPTION` unchanged
- [x] `plan-create` SKILL: invocation, interview Group C, Step 4 header, Step 5 registration updated
- [x] Canonical header line `> **Release:** <kind>` documented as the authority (D2)
- [x] parse-args bats updated and passing
- [x] `shellcheck` clean; `shfmt` applied
- [x] `script-review` run; `markdown-review` on `plan-create/SKILL.md`; findings fixed

---

## Phase 3 — INDEX schema (`plan-index.sh`)

### Goal

Record the release kind and a pending version at creation, fill the concrete version on
completion, and stop assuming version ↔ plan-id are bijective.

### Interfaces

- **Consumes:** the `RELEASE=<kind>` from `parse-args.sh` (Phase 2); the tag URL passed to
  `complete`.
- **Produces:** updated `plans/INDEX.md` column schema; `plan-index.sh` with no `tag_to_plan_id`.

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Edit `.claude/skills/plan-archive/scripts/plan-index.sh`:
   - `add <id> <title> --release <kind>` inserts a row with **Release** = `<kind>` and
     **Version** = `— (pending)`. (Retain a back-compatible `add <id> <title> <version>` form so
     legacy/manual rows still work, or accept both; document which.)
   - `complete <id> <tag-url>` extracts `X.Y.Z` from the tag URL and writes it into the
     **Version** column (it no longer needs to *derive* anything from the id).
   - **Delete `tag_to_plan_id`** and rewrite `repair`/`check` so they compare each row's stored
     version against the row's recorded tag URL — not against a version reconstructed from the
     plan id.
2. Update the `plans/INDEX.md` column header to add a **Release** column (historical rows get
   `—` in Release; their Version stays as-is — no back-migration).
3. Update the `plan-index.bats` suite: `add` writes pending + release; `complete` fills version
   from the tag URL; `repair`/`check` operate without `tag_to_plan_id`; historical rows untouched.

### Checklist

- [x] `add` records `Release=<kind>` and `Version=— (pending)`
- [x] `complete` fills `Version` from the tag URL
- [x] `tag_to_plan_id` deleted; `repair`/`check` no longer assume bijection
- [x] `plans/INDEX.md` gains a **Release** column; historical rows unchanged
- [x] `plan-index.bats` updated and passing
- [x] `shellcheck` clean; `shfmt` applied
- [x] `script-review` run; `markdown-review` on changed markdown (`plans/INDEX.md`); findings fixed

---

## Phase 4 — Land-time wiring (`tag-release.sh` + `plan-final-tag.sh` + `gh-pr-merge`)

### Goal

Tag the master merge commit with the land-time-computed version, retrying on collision, while
keeping is-final detection and a legacy fallback intact.

### Interfaces

- **Consumes:** `next-version.sh` (Phase 1); the plan-header `Release:` line (Phase 2).
- **Produces:** `.claude/skills/gh-pr-merge/scripts/tag-release.sh`; updated `plan-final-tag.sh`;
  updated `gh-pr-merge` SKILL Step 6.

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Write `tag-release.sh` (compute → tag → push → retry on collision):

   ```bash
   #!/usr/bin/env bash
   set -euo pipefail
   # tag-release.sh — compute the next version from a bump kind, tag HEAD, push to origin,
   # retrying if another plan-final merge grabbed the version first.
   # Usage: tag-release.sh --bump major|minor|patch --message "MSG" [--max-retries N]
   DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
   BUMP=""; MSG=""; RETRIES=5
   while [[ $# -gt 0 ]]; do
       case "$1" in
           --bump)        BUMP="${2:-}"; shift 2 ;;
           --message)     MSG="${2:-}"; shift 2 ;;
           --max-retries) RETRIES="${2:-}"; shift 2 ;;
           *) echo "Error: unknown argument '$1'" >&2; exit 1 ;;
       esac
   done
   [[ -n "$BUMP" && -n "$MSG" ]] || { echo "Error: --bump and --message required" >&2; exit 1; }

   attempt=0
   while (( attempt < RETRIES )); do
       attempt=$((attempt + 1))
       # Capture separately so a next-version.sh failure surfaces here, not later as an
       # opaque `set -u` unbound-$VERSION_TAG error (eval hides a failing command sub).
       NV_OUT="$(bash "$DIR/next-version.sh" --bump "$BUMP")" || {
           echo "Error: next-version.sh failed" >&2; exit 1; }
       eval "$NV_OUT"                                         # sets VERSION_TAG
       git tag -a "$VERSION_TAG" -m "$MSG"
       if git push origin "$VERSION_TAG" 2>/dev/null; then
           echo "TAGGED=$VERSION_TAG"; exit 0
       fi
       git tag -d "$VERSION_TAG" >/dev/null 2>&1 || true      # collision — recompute & retry
       git fetch --tags --quiet 2>/dev/null || true
   done
   echo "Error: could not push a unique version tag after $RETRIES attempts" >&2
   exit 1
   ```

2. Edit `plan-final-tag.sh`:
   - Keep title parsing, `MAX_PHASE`, and `IS_PLAN_FINAL` exactly as-is.
   - When `IS_PLAN_FINAL=true`, read the plan file's `> **Release:** <kind>` header:
     - **Header present** → emit `RELEASE=<kind>` (the skill then calls `tag-release.sh`).
     - **Header absent** → legacy path: emit the derived `VERSION_TAG=0.N.M` as today (D3).
   - Keep `derive_version_tag` for the legacy branch.
3. Edit `gh-pr-merge/SKILL.md` Step 6:
   - If `RELEASE=<kind>` was emitted → run
     `tag-release.sh --bump <kind> --message "Plan M complete — <summary>"` and report `TAGGED=`.
   - Else if `VERSION_TAG=` was emitted (legacy) → tag exactly as today.
   - Document the collision-retry behavior and the manual-recovery command if retries exhaust.
4. Write `tag-release.bats`: mock/stub `git push` to fail once then succeed (verify retry
   recomputes against a bumped max); success path prints `TAGGED=`; missing args exit 1.

### Checklist

- [x] `tag-release.sh` created, executable; retries on push rejection, bounded by `--max-retries`
- [x] `plan-final-tag.sh` is-final detection byte-for-byte unchanged
- [x] `plan-final-tag.sh` emits `RELEASE=` when header present, legacy `VERSION_TAG=` when absent
- [x] `gh-pr-merge` Step 6 branches on `RELEASE=` vs `VERSION_TAG=`; retry + manual recovery documented
- [x] `tag-release.bats` (mocked push) and updated `plan-final-tag.bats` pass
- [x] `shellcheck` clean; `shfmt` applied
- [x] `script-review` run; `markdown-review` on `gh-pr-merge/SKILL.md`; findings fixed

---

## Phase 5 — Exports, Docs, CHANGELOG

### Goal

Update project documentation and skill prose so the label/semver-at-land model is authoritative,
and pass a context-efficiency audit.

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. `.claude/PROJECT.md` — replace the *"Plan numbers → version tags"* table with the new model:
   plan IDs are Dewey **labels**; versions are standard semver **assigned at land** from a
   declared release kind; document the `> **Release:** <kind>` header as the authority (D2) and
   the legacy fallback (D3).
2. `CLAUDE.md` — update the "Plan and phase numbering" section to drop the `Plan N → 0.N.0`
   equivalence; state that versions are chosen as a bump kind at creation and computed at land.
   Keep the section a map (no duplicated script procedure).
3. `CHANGELOG.md` — add an entry per phase of this plan; note the versioning-scheme change and the
   `0.3.2`-as-last-legacy-tag boundary. Update any Evolution/progress table.
4. Confirm the four touched skills' `description:` fields are still WHEN-only, third person,
   ≤ 500 chars.
5. Run `/context-review`; resolve all Must-fix items. Remove any stale references.

### Checklist

- [x] `.claude/PROJECT.md` versioning section rewritten; `Plan N → 0.N.0` table removed
- [x] `CLAUDE.md` numbering section updated; still a map (no duplicated procedure)
- [x] `CHANGELOG.md` entries added for all phases; scheme-change + `0.3.2` boundary noted
- [x] `CHANGELOG.md` overall-progress/Evolution table updated for the scheme change
- [x] Touched skill descriptions verified WHEN-only, third person, ≤ 500 chars
- [x] `/context-review` run; all Must-fix items resolved; stale references removed
- [x] `markdown-review` on all changed markdown; findings fixed
- [x] N/A — no Swift symbols (no doc comments), `CLAUDE.md` overview reference table unchanged,
      no new skills created (skill-body edits only)

---

## Phase 6 — Commit & Tag

### Goal

Create the `0.3.2` release commit; the tag is applied by `gh-pr-merge` via the **legacy** path
(this plan carries no `Release:` header — D3).

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. `git status` — confirm working tree clean; stage anything outstanding.
2. Commit:

   ```text
   Plan 3.2 · Phase 6 — Commit & Tag

   Land-time semantic versioning: plan IDs decoupled from version tags. Release
   kind (major/minor/patch) is declared at creation; the concrete version is
   computed at land from the max tag with a collision-retry loop. Legacy
   derive-from-number path retained; this plan is the last tagged that way (0.3.2).

   Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>
   ```

3. On merge, `gh-pr-merge` runs `plan-final-tag.sh`; with no `Release:` header it takes the
   legacy branch and derives `VERSION_TAG=0.3.2`, tagging the master merge commit.
4. Confirm:

   ```bash
   git ls-remote --tags origin | grep -E 'refs/tags/0\.3\.2$'
   ```

### Checklist

- [x] Working tree clean
- [x] Commit created with the correct message format
- [x] `gh-pr-merge` legacy path derived `0.3.2` (no `Release:` header) — verified by
      `plan-final-tag.sh --plan 3.2 --phase 6` emitting `VERSION_TAG=0.3.2`, no `RELEASE=`
- [ ] Tag `0.3.2` on the master merge commit and pushed to origin — deferred to land-time (`gh-pr-merge`)
- [ ] `plans/INDEX.md` Plan 3.2 row marked complete with the `0.3.2` tag URL — deferred to land-time

---

## Open Questions

- **Which bats file holds the `parse-args.sh` suite?** The scout reported it under
  `plan-archive/tests/parse-args.bats` though the script lives in `plan-create/scripts/`. Confirm
  the actual location at the start of Phase 2 and update in place; do not create a duplicate.
- **`plan-implement` / `land-branch` awareness of `RELEASE=`.** Phase 4 wires `gh-pr-merge`
  directly. If `plan-implement` or `land-branch` pass any version assumption through to the merge
  step, confirm they forward `RELEASE=` cleanly rather than a derived version. Resolve during
  Phase 4 implementation; escalate to a new phase only if a non-trivial change surfaces.

---

## Implementation History

- `96a21c3` Plan 3.2 · Phase 0 — Housekeeping
- `8a24136` Plan 3.2 · Phase 1 — Version algebra
- `d69e143` Plan 3.2 · Phase 2 — Release kind at creation
- `7c257cd` Plan 3.2 · Phase 3 — INDEX schema
- `08d91d9` Plan 3.2 · Phase 4 — Land-time wiring
- `cf0283b` Plan 3.2 · Phase 5 — Exports, Docs, CHANGELOG
- `31628b2` Plan 3.2 · Phase 6 — Commit & Tag
- `0505faa` plans/INDEX.md: mark Plan 3.2 complete
