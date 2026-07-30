# Land-path hardening

> **Release:** patch
> **Landed:** 0.3.15

---

## Overview

The plan-final land path and its supporting tooling still carry a set of latent, high-severity
defects — several of which have already recurred and caused real damage: a partial git-bug store
silently **wipes rows out of `plans/INDEX.md`**, the bot cannot produce a **verified-signed**
commit the `master` ruleset will accept, `plan-tag-on-merge.sh` tagged the **wrong commit** (an
orphaned branch tip, not the squash merge), and `plan-land-prep`'s re-stamp is **not idempotent**
on a `SOURCE=gitbug` plan. A fifth defect — an empty file-argument list turning a lint run into a
**repo-wide `markdownlint --fix` corruption** — was already fixed in `0.3.13` (`run-linters.sh`
now short-circuits on an empty list, re-asserts non-emptiness at the `--fix` call site, and carries
an `ea4be97` regression pin); this plan **regression-locks** that guard so a future refactor cannot
silently reintroduce the corruption path. This plan hardens each of these so the land path is safe
to run unattended and no tooling operation can corrupt the repository.

This is a **tooling/meta plan**: it touches only `.claude/` scripts, skills, hooks, and their
`bats` tests — **no Swift library sources, no `Package.swift`**. Each work item traces to a filed
bug:

| Bug | Item |
|---|---|
| `327a9c3` (lead) | `plan-index.sh add` regenerates INDEX from a **partial** `kind:plan` store (2 of 30) → wipes 28 rows; blocks `plan-create` Step 5 |
| `8ac6cb5` | Fresh-clone store ignition: converge to `SOURCE=gitbug` or lean on file fallback? (resolved by the completeness gate below) |
| `ea4be97` | `run-linters.sh` empty file-arg list triggers repo-wide `markdownlint --fix` corruption (**already fixed in `0.3.13`**; Phase 2 verifies + regression-locks the guard) |
| `6d28713` | Bot-identity setup omits commit signing; `master` ruleset requires verified signatures |
| `14a41a0` | `plan-tag-on-merge.sh` tagged an orphaned branch commit, not the squash merge commit |
| `c43fb6b` | `plan-land-prep` re-stamp is not idempotent for a `SOURCE=gitbug` plan (duplicate `landed:` label + projection clobber) |
| `2b206ff` | `is_schedulable_label` / `DATE_SLUG_RE` date-slug regex: canonical def in `plan-labels.sh` re-copied verbatim into 2 consumers (`plan-cutover.sh`, `plan-migrate.sh`) — drift risk |

### Delivered vs. deferred

| | Current (`0.3.13`) state | This plan's end state |
|---|---|---|
| INDEX source-of-truth | `gitbug_is_source` flips `true` on ≥ 1 `kind:plan` bug → `add` regenerates from a partial store and drops file-only rows | Gitbug is source **only** when store plan-count == file plan-count; otherwise `add` falls through to an additive file-append |
| Fresh-clone store decision (`8ac6cb5`) | Unresolved open question | Resolved: completeness gate makes an incomplete store a no-op for INDEX generation; file fallback stays authoritative until the store is whole |
| `run-linters.sh` with no files | Already a guarded no-op — early `exit 0` on an empty list + a `--fix` call-site re-assertion + an `ea4be97` regression pin, all shipped in `0.3.13` | Same guard, now a **standing plan contract**: Phase 2 verifies the guard + re-assertion + regression pin are present and green (no code change on the expected path), then closes `ea4be97` |
| Bot commit signing | Not configured; maintainer's global GPG key mis-signs bot commits as `rvsrvs` | `assert-bot-identity.sh` configures repo-local SSH signing (`gpg.format=ssh`, bot `user.signingkey`, `commit.gpgsign=true`) and asserts a verifiable signed commit |
| Post-merge tag target | `plan-tag-on-merge.sh` could tag a non-ancestor branch tip | Post-tag assertion: tag commit == `MERGE_COMMIT` **and** is an ancestor of `origin/master`, else HALT |
| `plan-land-prep` re-stamp | Adds a second `landed:` label + clobbers the projection on re-run | Idempotent: dedupes the `landed:` label and renders a single `Landed:` header |
| Date-slug regex | Defined in `plan-labels.sh` and re-duplicated in `plan-cutover.sh` + `plan-migrate.sh` | Single source in `plan-labels.sh`; all consumers source it |

### Unchanged behaviors

Explicit regression contract — these must behave identically after this plan:

- `plan-index.sh complete` keeps filling the concrete version from the tag URL at land; only the
  **source-selection gate** changes, not the row format.
- `run-linters.sh` keeps its normal behavior when given a non-empty file list (staged or explicit).
- `assert-bot-identity.sh` keeps its existing identity + admin-false assertions; signing config is
  **added**, not substituted.
- `plan-tag-on-merge.sh` keeps tagging the merge commit via the existing detach path; the plan
  **adds an assertion**, it does not change the tag-write mechanism.
- `plan-labels.sh`'s `DATE_SLUG_RE` grammar is unchanged; consumers switch from a copy to sourcing
  the canonical definition — no grammar change.
- `plan-project.sh` round-trip fidelity (`75ef154`, `20509c3`) is **out of scope** and unchanged.

---

## Non-Goals

- Does **not** fix `plan-project.sh` lossy / non-re-importable round-trip (`75ef154`, `20509c3`) —
  a deeper change deferred to a follow-up plan.
- Does **not** touch any Swift library source or `Package.swift`.
- Does **not** rewrite the git-bug read-path deadlock workaround (chunk-per-process + flock); it
  reuses the existing `with_store_lock` discipline.
- Does **not** provision or rotate the bot's SSH signing key material — it assumes the key exists
  on the machine and configures git to use it (key provisioning stays a one-time human step).

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Completeness gate mis-counts (store vs file) and blocks a legitimate `add` | Med | Count `kind:plan` bugs and `plans/*.md` (excluding `INDEX.md`) with explicit, tested helpers; on any parse failure fall through to file-append (fail-safe, never regen); bats fixtures for whole/partial/empty store |
| Signing config assumes a key that isn't present on a fresh clone | Med | `assert-bot-identity.sh` verifies the configured key produces a `git log --show-signature` "Good signature"; if absent, HALT with setup instructions rather than committing unsigned |
| `plan-tag-on-merge` ancestor assertion false-positives on a legitimate re-tag | Low | Assert only `tag commit == MERGE_COMMIT` and `merge-base --is-ancestor` of `origin/master`; leave the existing collision-retry path untouched |
| Regex de-duplication changes behavior via a subtle sourcing bug | Low | Keep the identical grammar string; add a bats case asserting each consumer resolves the same accept/reject set on a shared fixture list |
| A phase stalls mid-plan | Low | Each phase is an independent script + its bats file; a stalled phase leaves prior phases fully landed and committed — no cross-phase state |

---

## Global Constraints

- Every script starts with `#!/opt/homebrew/bin/bash` (brew bash 5); never stock `/bin/bash` 3.2.
- No `mapfile`/`readarray` in raw Bash-tool calls; array/loop logic lives in a script.
- **Guard every non-empty list before expanding it into a mutating command** (`--fix`, `rm`,
  `git add`, restore) — the `ea4be97` failure class.
- All new/changed scripts pass the canonical gate: `shfmt -d -i 4 -ci` and `shellcheck`.
- Every script change is covered by a `bats` case wired into the aggregator (`run-tests.sh`).
- All git-bug store reads/writes run under the existing store flock (`with_store_lock`); label
  writes additionally use the `with_gitbug_lock` write-retry wrapper, matching the existing
  `landed:` / status writers in `plan-bug.sh`.
- No direct `master` push; the plan lands as a merge-ready PR per the master-safe spine.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | Clean tree, confirm `0.3.13` tag, close stale STOP artifacts |
| 1 | INDEX completeness gate | `plan-index.sh` treats gitbug as source only on a whole store; resolves `327a9c3` + `8ac6cb5` |
| 2 | Lint-arg guard regression-lock | Verify `run-linters.sh` empty-arg guard + `ea4be97` regression pin present and green (`ea4be97`, already fixed in `0.3.13`) |
| 3 | Bot commit signing | Repo-local SSH signing folded into `assert-bot-identity.sh` (`6d28713`) |
| 4 | Correct tag target | `plan-tag-on-merge.sh` post-tag ancestor/merge-commit assertion (`14a41a0`) |
| 5 | Idempotent re-stamp | `plan-land-prep` dedupes `landed:` label + single-render projection (`c43fb6b`) |
| 6 | Regex single-source | Collapse `DATE_SLUG_RE` to `plan-labels.sh`; consumers source it (`2b206ff`) |
| 7 | Exports, Docs, CHANGELOG | Skill/reference doc corrections, CHANGELOG, close fixed bugs (exports N/A — bash-only plan) |
| 8 | Commit & Tag | `0.3.14` annotated tag (computed at land) |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Store-completeness gate for INDEX source | Partial store (2 of 30) regenerated INDEX and wiped 28 rows (`327a9c3`); recurrence of `8b0f94a` | (a) non-empty guard only; (b) require store plan-count == file plan-count | (b) — completeness gate; also resolves `8ac6cb5` |
| D2 | Empty-arg lint is a hard no-op | `run-linters.sh` fell through to repo-wide `--fix` (`ea4be97`); recurred twice | (a) default to staged; (b) guard + no-op on empty | (b) — never run `--fix` on an empty/unscoped list |
| D3 | Repo-local SSH signing in identity setup | `master` ruleset needs verified sigs; global GPG mis-signs as `rvsrvs` (`6d28713`) | (a) assert-only; (b) configure repo-local SSH signing | (b) — configure + assert a Good signature, HALT if key absent |
| D4 | Assert tag == merge commit ∧ ancestor of origin/master | `plan-tag-on-merge.sh` tagged an orphaned branch tip (`14a41a0`) | (a) trust the detach; (b) post-tag assertion | (b) — verify commit identity + ancestry, HALT otherwise |
| D5 | Single-source the date-slug regex | `DATE_SLUG_RE` re-copied into 2 consumers beyond the canonical def (`2b206ff`) | (a) leave copies with a drift comment; (b) source the canonical def | (b) — one definition in `plan-labels.sh`, consumers source it |

### D1 — Store-completeness gate for INDEX source

`gitbug_is_source()` currently returns true when **any** `kind:plan` bug exists. During the
0.3.10/0.3.13 migrations the store was only partially populated, so `plan-index.sh add`
regenerated `plans/INDEX.md` from an incomplete graph and dropped every file-only row. The fix
makes gitbug authoritative for INDEX generation **only** when the store is whole — store
`kind:plan` count equals the on-disk `plans/*.md` count (excluding `INDEX.md`). An incomplete
store falls through to the additive single-row file-append path, which never touches existing
rows. This simultaneously answers `8ac6cb5`: a fresh clone with an empty/partial store leans on
the file fallback until the store converges, at which point gitbug takes over automatically.

### D2 — Empty-arg lint is a hard no-op

When `run-linters.sh` is invoked with no explicit files and finds no staged markdown, the file
array is empty; the old code path still reached `markdownlint --fix`, which — with no path
arguments — globs the entire repository and rewrites it in place. The zsh-runs-the-Bash-tool
`mapfile`-yields-empty hazard made this a recurred danger. The guard: if the resolved file
list is empty, log and exit 0 **before** any `--fix`/mutating invocation. `--fix` is only ever
reached with a verified non-empty, explicitly-scoped list. This guard — plus a `--fix` call-site
re-assertion and an `ea4be97` regression pin — **already shipped in `0.3.13`**; Phase 2 is
therefore a **verification / regression-lock** gate asserting the invariant still holds, not a new
code change.

### D3 — Repo-local SSH signing in identity setup

The `master` ruleset requires verified commit signatures. The bot's commits were unsigned (or
mis-signed by the maintainer's global GPG key, verifying as `rvsrvs`, not `rvsrvs-reduced`).
`assert-bot-identity.sh` gains a signing block that sets, repo-locally, `gpg.format=ssh`,
`user.signingkey` to the bot's SSH signing key, and `commit.gpgsign=true`, then asserts that a
test commit (or `HEAD`) shows a "Good signature". If the key is absent, it HALTs with setup
instructions rather than producing an unmergeable commit — mirroring the manual fix applied at the
0.3.11 land.

### D4 — Assert tag == merge commit ∧ ancestor of origin/master

At the 0.3.11 land, `plan-tag-on-merge.sh` pushed `0.3.11` pointing at `9b32dae` — the pre-merge
branch tip the squash orphaned — instead of the master merge commit. The mechanism (detach HEAD
to `MERGE_COMMIT`, tag HEAD) is retained; the plan adds a **post-tag assertion**: the object the
tag points to must equal `MERGE_COMMIT` and must satisfy `git merge-base --is-ancestor <tag> origin/master`.
On failure it HALTs (leaving the mistake visible) rather than pushing a tag onto an orphaned
commit.

### D5 — Single-source the date-slug regex

`DATE_SLUG_RE` is defined canonically in `plan-labels.sh` and re-copied verbatim into
`is_schedulable_label` in `plan-cutover.sh` and `plan-migrate.sh` — two inline copies of the
canonical definition — inviting silent drift. Consumers switch to sourcing the single canonical
definition. The grammar string is unchanged; a bats case asserts every consumer accepts/rejects an
identical fixture set.

---

## Phase 0 — Housekeeping

### Goal

Confirm a clean tree on `0.3.13`, and close the stale auto-filed `plan-implement` STOP artifacts
whose plans have already landed.

### Prerequisites

Plan `2026-07-29-verified-git-bug-store-migration-and-mechanical-land` landed `0.3.13` `[x]`.

### Steps

1. `git status` — confirm the working tree is clean; `git describe --tags HEAD` reports a `0.3.13`
   ancestor.
2. Confirm the stale STOP artifacts are closed — `ac8a4ad`, `ad33cd9` (master-safe → 0.3.11),
   `b125ce1`, `30fdc3e` (store-migration → 0.3.13), and the already-fixed root cause `af2bd3c`
   (retired-ledger, fixed in commit `7192388`); all five are already `[closed]` in the live store.
   If any is still open, close it with `git bug bug status close <id>` under the store flock
   (tolerate an already-closed bug — the close is a benign no-op).
3. Confirm no other STOP artifact references an already-landed plan.

### Checklist

- [x] Working tree clean; `0.3.13` is an ancestor of HEAD
- [x] `ac8a4ad`, `ad33cd9`, `b125ce1`, `30fdc3e` confirmed closed (close if any still open)
- [x] `af2bd3c` verified fixed (commit `7192388`) and confirmed closed
- [x] `shellcheck` / `shfmt -d -i 4 -ci` clean on any script touched

---

## Phase 1 — INDEX completeness gate

### Goal

Make `plan-index.sh` treat the git-bug store as the INDEX source **only** when it is complete,
otherwise fall through to an additive file-append that never wipes existing rows.

### Interfaces

- **Consumes:** `gitbug_is_source()`, the `add` subcommand, `with_store_lock` in
  `.claude/skills/plan-archive/scripts/plan-index.sh`.
- **Produces:** a completeness-gated `gitbug_is_source()` (store `kind:plan` count == on-disk
  `plans/*.md` count) consumed by `add`/`complete`.

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Add a helper that counts `kind:plan` bugs in the store (under `with_store_lock`) and a helper
   that counts `plans/*.md` files excluding `INDEX.md`.
2. Change `gitbug_is_source()` to return true only when both counts are equal and non-zero; on any
   count/parse failure, return false (fail-safe → file-append).
3. Verify the `add` path, when the gate is false, appends a single `do_add`-format row
   byte-identically to the existing file-append output — never regenerating the whole file.
4. Add bats cases: whole store → gitbug source; partial store (fewer bugs than files) → file-append,
   existing rows preserved; empty store → file-append; malformed count → file-append.

### Checklist

- [x] `gitbug_is_source()` requires store-count == file-count (non-zero)
- [x] Partial store no longer regenerates INDEX (28-row-wipe class fixed)
- [x] `8ac6cb5` resolved: fresh/partial store leans on file fallback
- [x] Verified by — `plan-index.bats` cases: whole / partial / empty / malformed store
- [x] `run-tests.sh` green; `shfmt -d -i 4 -ci` + `shellcheck` clean
- [x] `script-review` skill run; findings fixed

---

## Phase 2 — Lint-arg guard regression-lock

### Goal

Verify (regression-lock) that `run-linters.sh`'s empty-arg guard cannot be silently lost: the early
empty-list `exit 0`, the belt-and-suspenders `--fix` call-site re-assertion, and the `ea4be97`
regression pin must all be present and green. The guard already shipped in `0.3.13`; this phase
makes its continued presence a standing plan contract and restores it only if a refactor has
dropped it.

### Interfaces

- **Consumes:** the empty-list early guard (`run-linters.sh:47-50`) and the `--fix` call-site
  `${#files[@]} -gt 0` re-assertion (`run-linters.sh:55-59`) in
  `.claude/skills/markdown-review/scripts/run-linters.sh`, plus the `ea4be97` regression pin in
  `.claude/skills/markdown-review/tests/run-linters.bats`.
- **Produces:** no code change on the expected path — a verified-present invariant and a closed
  `ea4be97`; a restored guard only if any element is found missing.

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Confirm the early guard exits 0 before any `markdownlint`/`--fix` call on an empty resolved
   list, and that the `--fix` call site re-asserts `${#files[@]} -gt 0` (no bare
   `markdownlint --fix`).
2. Confirm the `ea4be97` regression pin (`empty file list never invokes markdownlint --fix`) is
   present in `run-linters.bats` and passes under `run-tests.sh`.
3. If any element is missing, restore it (guard, re-assertion, or pin) to match the design; on the
   expected path this phase makes no code change.

### Checklist

- [x] Early empty-list guard present: `exit 0` before any `--fix`
- [x] Call-site `${#files[@]} -gt 0` re-assertion present (no bare/unscoped `markdownlint --fix`)
- [x] `ea4be97` regression pin present and green in `run-linters.bats`
- [x] `run-tests.sh` green; `shfmt -d -i 4 -ci` + `shellcheck` clean
- [x] `script-review` skill run (or N/A — no script change); findings fixed

---

## Phase 3 — Bot commit signing

### Goal

Fold repo-local SSH commit signing into `assert-bot-identity.sh` so the bot produces a
verified-signed commit the `master` ruleset accepts, or HALTs with setup instructions.

### Interfaces

- **Consumes:** the identity/admin assertions in `.claude/scripts/assert-bot-identity.sh`.
- **Produces:** repo-local `gpg.format=ssh`, bot `user.signingkey`, `commit.gpgsign=true` config +
  a "Good signature" assertion.

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Add a signing block: set (repo-local) `gpg.format=ssh`, `user.signingkey` to the bot SSH signing
   key path, `commit.gpgsign=true`.
2. Assert the configured key yields a "Good signature" (e.g. `git log --show-signature -1` or a
   dry-run signed object); if the key is absent, HALT with instructions (do not commit unsigned).
3. Ensure the maintainer's global GPG signing does not shadow the repo-local SSH key.
4. Add bats cases: key present → config asserted; key absent → HALT with instructions (mock the key
   presence check).

### Checklist

- [x] Repo-local SSH signing configured by `assert-bot-identity.sh`
- [x] "Good signature" asserted; key-absent path HALTs with instructions
- [x] Existing identity + admin-false assertions unchanged
- [x] Verified by — `assert-bot-identity.bats` key-present / key-absent cases
- [x] `run-tests.sh` green; `shfmt -d -i 4 -ci` + `shellcheck` clean
- [x] `script-review` skill run; findings fixed

---

## Phase 4 — Correct tag target

### Goal

Add a post-tag assertion to `plan-tag-on-merge.sh` that the tag points at the squash merge commit
and is an ancestor of `origin/master`, HALTing otherwise.

### Interfaces

- **Consumes:** `tag_actual()` / the detach-to-`MERGE_COMMIT` path in
  `.claude/scripts/plan-tag-on-merge.sh`.
- **Produces:** a post-tag assertion (`tag commit == MERGE_COMMIT` ∧ ancestor of `origin/master`).

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. After the tag write, resolve the tagged object (`git rev-list -n1 <tag>`), assert it equals
   `MERGE_COMMIT`.
2. Assert `git merge-base --is-ancestor <tagged-commit> origin/master`.
3. On failure, HALT (do not push the tag) with a message naming the actual vs expected commit.
4. Add bats cases: tag on merge commit → pass; tag on an orphaned/non-ancestor commit → HALT.

### Checklist

- [x] Post-tag assertion: tagged commit == `MERGE_COMMIT`
- [x] Post-tag assertion: tagged commit is an ancestor of `origin/master`
- [x] Orphaned-commit case HALTs before push
- [x] Verified by — `plan-tag-on-merge.bats` merge-commit / orphaned-commit cases
- [x] `run-tests.sh` green; `shfmt -d -i 4 -ci` + `shellcheck` clean
- [x] `script-review` skill run; findings fixed

---

## Phase 5 — Idempotent re-stamp

### Goal

Make `plan-land-prep`'s re-stamp idempotent for a `SOURCE=gitbug` plan: dedupe the `landed:` label
and render a single `Landed:` header rather than accumulating duplicates and clobbering the
projection.

### Interfaces

- **Consumes:** the `landed:` label write + projection render in `.claude/scripts/plan-land-prep.sh`
  (and the `.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh --stamp-landed` writer it calls —
  note `plan-final-tag.sh` lives under the `gh-pr-merge` skill, not `.claude/scripts/`).
- **Produces:** an idempotent re-stamp — one `landed:` label, one `Landed:` header line.

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Before adding a `landed:` label, remove any existing `landed:*` label under `with_gitbug_lock`
   (the same write-retry wrapper the existing `landed:` writer at `plan-bug.sh:283` uses; per the
   recorded retry recipe in bug `c43fb6b`).
2. Ensure the projection render emits exactly one `Landed:` header even on a second run.
3. Add bats cases: first stamp → one label/header; re-stamp → still one label/header (idempotent).

### Checklist

- [x] Re-stamp removes the prior `landed:` label before adding the new one
- [x] Exactly one `Landed:` header rendered on re-run
- [x] Verified by — `plan-land-prep.bats` idempotent re-stamp case
- [x] `run-tests.sh` green; `shfmt -d -i 4 -ci` + `shellcheck` clean
- [x] `script-review` skill run; findings fixed

---

## Phase 6 — Regex single-source

### Goal

Collapse the date-slug regex to the single canonical definition in `plan-labels.sh`; all consumers
source it rather than re-copying the grammar.

### Interfaces

- **Consumes:** `DATE_SLUG_RE` in `.claude/scripts/plan-labels.sh`; `is_schedulable_label` copies in
  `.claude/scripts/plan-cutover.sh` and `.claude/scripts/plan-migrate.sh`.
- **Produces:** consumers sourcing the canonical `DATE_SLUG_RE` (no local copies).

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. Confirm `plan-labels.sh` exports/defines `DATE_SLUG_RE` in a sourceable form.
2. Replace the duplicated regex/`is_schedulable_label` bodies in `plan-cutover.sh` and
   `plan-migrate.sh` with a source of the canonical definition; keep the grammar string identical.
3. Add a bats case asserting each consumer accepts/rejects an identical date-slug fixture set.

### Checklist

- [x] `DATE_SLUG_RE` defined once (`plan-labels.sh`); consumers source it
- [x] No date-slug grammar copies remain in `plan-cutover.sh` / `plan-migrate.sh`
- [x] Verified by — a bats case: all consumers agree on a shared accept/reject fixture list
- [x] `run-tests.sh` green; `shfmt -d -i 4 -ci` + `shellcheck` clean
- [x] `script-review` skill run; findings fixed

---

## Phase 7 — Exports, Docs, CHANGELOG

### Goal

Correct affected skill/reference docs, record the CHANGELOG entry, and close the bugs this plan
fixes. The canonical "Exports" items are all **N/A** for this bash-only tooling/meta plan and are
recorded as such below rather than left silent.

### Prerequisites

Phase 6 checklist all `[x]`.

### Steps

1. **Exports (all N/A — bash-only plan, recorded explicitly):** no public Swift symbols (no
   doc-comment requirement); no new skills (no CLAUDE.md skill-list update); no change to the
   CLAUDE.md reference-document overview table (Vision / VisionSupplement / GADT / Evolution / INDEX
   untouched); no stale skill references to remove. Note these N/A items in the CHANGELOG entry as
   prior meta plans did.
2. Update any skill prose that describes the changed behaviors (`plan-archive`/`plan-index`,
   `markdown-review`, land scripts) to match the new gates.
3. Run `/context-review`; resolve Must-fix items (CLAUDE.md stays a ≤ 100-line map).
4. Add a CHANGELOG entry per phase; update the CHANGELOG.md "Evolution series — overall progress"
   table row (this is the CHANGELOG progress table, not `Evolution.md`).
5. Close the fixed bugs on land: `327a9c3`, `8ac6cb5`, `ea4be97` (verified already-fixed in
   `0.3.13`; Phase 2 regression-locked it), `6d28713`, `14a41a0`, `c43fb6b`, `2b206ff` (under the
   store flock).

### Checklist

- [x] Exports N/A recorded: no public Swift symbols (no doc-comment requirement); no new skills
- [x] CLAUDE.md reference-document overview table: no change required (N/A — no reference doc touched)
- [x] No stale skill references to remove (N/A)
- [x] Skill/reference docs reflect the new gates
- [x] `/context-review` run; Must-fix items resolved
- [x] CHANGELOG entries added for all phases; CHANGELOG.md "Evolution series — overall progress" row updated
- [x] Fixed bugs closed (`327a9c3`, `8ac6cb5`, `ea4be97`, `6d28713`, `14a41a0`, `c43fb6b`, `2b206ff`)
- [x] `markdown-review` skill run; lint clean

---

## Phase 8 — Commit & Tag

### Goal

Create the release commit and annotated tag (concrete version computed at land from the declared
`patch` release kind — next after origin's max tag; as of Phase 7, origin max is `0.3.14`, so
prospective is **`0.3.15`** unless another plan lands first).

### Prerequisites

Phase 7 checklist all `[x]`.

### Steps

1. `git status` — confirm the working tree is clean.
2. Stage any files not yet committed.
3. Commit with the canonical plan-final message format.
4. Land via the master-safe spine (on-branch version stamp + INDEX row + PR); STOP at a merge-ready
   PR — the maintainer merges, then the bot pushes only the annotated tag ref.

### Checklist

- [ ] Working tree clean
- [ ] Commit created with correct message format
- [ ] Land-time version computed from `origin` max tag + `patch` bump
- [ ] Merge-ready PR opened; STOP for maintainer merge (no `master` push)

---

## Open Questions

- **OQ1** — Does the bot SSH signing key already exist on every machine that runs the land, or
  should Phase 3 also document a one-time provisioning step outside `assert-bot-identity.sh`?
  (Resolved-by-default: key provisioning stays a human step; the script HALTs if absent.)
- **OQ2** — Should the completeness gate (Phase 1) also emit a one-line `log()` naming the
  store-vs-file drift when it falls through to file-append, so a partial store is visible rather
  than silent? (Recommended: yes, per the "no silent caps" principle.)

---

## Implementation History

- `2689ce0` Plan 2026-07-30-land-path-hardening · Phase 0 — Housekeeping
- `da0078f` Plan 2026-07-30-land-path-hardening · Phase 1 — INDEX completeness gate
- `270b051` Plan 2026-07-30-land-path-hardening · Phase 2 — Lint-arg guard regression-lock
- `bc6ec25` Plan 2026-07-30-land-path-hardening · Phase 3 — Bot commit signing
- `fe2aa8e` Plan 2026-07-30-land-path-hardening · Phase 4 — Correct tag target
- `2c8785d` Plan 2026-07-30-land-path-hardening · Phase 5 — Idempotent re-stamp
- `ee15b61` Plan 2026-07-30-land-path-hardening · Phase 6 — Regex single-source
- `8ad9abf` Plan 2026-07-30-land-path-hardening · Phase 7 — Exports, Docs, CHANGELOG
