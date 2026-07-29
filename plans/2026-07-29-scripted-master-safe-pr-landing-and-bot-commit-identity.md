# Scripted, master-safe PR landing & bot commit identity

> **Release:** patch
> **Landed:** 0.3.11

---

## Overview

The plan-final land path is meant to be a completely mechanical, deterministic process. During
the `0.3.10` land it was not: it required repeated human-judgment recoveries, **wiped 28 INDEX
rows** via a partial-store regeneration, and **pushed twice directly to `master`** to patch on
the land-time version binding. This plan makes the land master-safe and fully scripted, and gives
Claude a **dedicated non-admin bot commit identity** so it commits and opens PRs as itself — never
as the maintainer, and never with the ability to reach `master`.

The keystone is a **version-before-merge inversion**: the concrete version is computed from
origin's max tag plus the declared bump _before_ the PR is merged, so the `Landed:` stamp, the
`plans/INDEX.md` row, and the implementation-history append all ride inside the PR's squash
commit. After the maintainer (the only party allowed to merge) merges, the bot pushes **only the
annotated tag ref** — a tag is not a branch push, so the `master` ruleset permits it. Nothing is
ever pushed straight to `master`.

This is a **tooling/meta plan**: it touches only `.claude/` scripts, skills, hooks, markdown, and
`.claude/settings.json` — **no Swift library sources, no `Package.swift`**. The full design spec
is `docs/specs/2026-07-29-scripted-master-safe-pr-landing-design.md`.

Each work item traces to a filed bug:

| Bug | Item |
|---|---|
| `f8d04b6` (lead) | Land path pushes directly to `master` (`gh-pr-merge` Step 6) — everything must go through a PR |
| `8b0f94a` | Land not mechanical; `plan-index.sh complete` WIPED 28 INDEX rows via partial-store regen |
| `9bdba6a` (closed) | PR-title format mismatch — the closed canary for the AI-title-parse class this plan eliminates |
| _new anchor_ | Claude commits under its own bot identity, not the maintainer's (filed in Phase 0) |

### Delivered vs. deferred

| | Current (`0.3.10`) state | This plan's end state |
|---|---|---|
| Push to `master` | Sanctioned by `gh-pr-merge` Step 6 (`git push origin HEAD:master`); admin identity can bypass the ruleset | Impossible for Claude: non-admin bot + `block-master-push.sh` hook + narrowed allow-list |
| Who merges | Claude squash-merges via `gh pr merge` | Only the maintainer merges; Claude STOPs at a merge-ready PR |
| Land-time version binding | Patched onto `master` post-merge (direct push) | Computed pre-merge, carried inside the PR squash commit |
| Commit identity | `Van Simmons <…@users.noreply.github.com>` (maintainer) | Dedicated bot `rvsrvs-reduced`; commits + PRs attribute to it |
| INDEX fill | `plan-index.sh complete` regenerates from a partial store → drops file-only rows | Additive single-row edit; whole-file regen never runs at land |
| Plan-final detection | Parses the AI-drafted PR title (`9bdba6a` class) | Plan label + final phase resolved explicitly, passed as arguments |
| Post-merge tag | Claude tags + pushes to `master` | Bot pushes only the annotated tag ref after verifying the maintainer's merge |

### Unchanged behaviors

Explicit regression contract — these must behave identically after this plan:

- `resync-worktree-after-squash.sh` and `enforce-worktree-branch.sh` keep their current
  semantics: they force-push the **worktree branch** (never `master`), which stays permitted.
- `next-version.sh` (`--bump` → `VERSION_TAG`) and `tag-release.sh` (compute→tag→push with
  collision retry + `plan:` trailer) keep their current behavior; this plan **reuses** them.
- `plan-final-tag.sh --stamp-landed --plan --version` keeps its idempotent `> **Landed:**`
  writer; this plan reuses it for the on-branch stamp.
- `plan-cutover.sh` keeps its idempotent, additive store-ignition semantics.
- `git-push` keeps pushing the worktree branch only; `gh-pr-create` keeps refusing to push.
- The Dewey dual-form resolvers are untouched (the immutable `plan: Plan3.8` trailer still
  resolves).
- Existing `bats` suites keep passing; the aggregator stays wired.

---

## Non-Goals

- No Swift library changes, no `Package.swift` dependency changes.
- Does **not** add GitHub Actions auto-tagging — declined in favour of the bot tag-ref push.
- Does **not** perform the full 30-plan git-bug store migration (`9bd5bc3`); the INDEX fill is
  kept additive precisely so this plan never depends on a fully-ignited store.
- Does **not** revert the content-correct commits already on `master` from the `0.3.10` land
  (`5ac32c5`, `afb8d4c`) — this plan fixes the _process_, not history.
- Does **not** create the bot GitHub account or grant it collaborator access — those are human
  prerequisites the maintainer performs (Phase 0 records them; Claude configures git/gh once the
  credentials exist).
- Does **not** change the `master` ruleset itself (already active as "Linear History and PRs").

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Bot account not yet created / auth not provisioned → Phase 1 blocked | High (timing) | Phase 0 human checklist gates Phase 1; the preflight HALTs with a clear message; Phases 2–3 (hook, `plan-land-prep.sh`) are identity-independent and can proceed in parallel |
| Admin bypass persists because Claude still acts as `rvsrvs` (admin can bypass the ruleset) | Med | Phase 1 land-preflight asserts active `gh` login == bot **and** repo `permissions.admin == false`; HALT on admin — mechanical proof the bypass is gone |
| Prospective version ≠ actual at tag time (a parallel plan-final landed between prep and merge) → wrong `Landed:`/INDEX baked into the squash | Low (solo repo) | `plan-tag-on-merge.sh` asserts `actual == prospective`; on drift it opens a **correction PR** (never a `master` push) and tags the actual version; pre-merge drift → re-run `plan-land-prep.sh` to update the PR branch |
| Additive INDEX fill diverges from the store projection once fully ignited | Low | The additive single-row edit writes exactly the projection's row shape; `plan-index.sh check` validates; full-store reconciliation is the separate `9bd5bc3` plan |
| `block-master-push.sh` over-blocks a legitimate push (worktree branch, tags) | Med | `bats` refspec matrix: deny only refspecs resolving to `master`; allow `wt/*` branch and tag pushes; model on the proven `block-raw-build.sh` deny/allow shape |
| Dual `gh` identity (bot vs `rvsrvs`) in one environment is fiddly to switch | Med | Phase 1 documents the `gh auth`/`git config` setup; the preflight verifies the active identity before any land op so a wrong-identity land is caught early |

---

## Global Constraints

Project-wide invariants every phase must respect (adapted for a tooling/meta plan):

- **No Swift or `Package.swift` changes** — `.claude/` scripts, skills, hooks, markdown, and
  `.claude/settings.json` only.
- **Claude/the bot must never push to `master` and never merge** — the invariant this plan
  enforces three ways (non-admin identity, `PreToolUse` hook, narrowed allow-list).
- All scripts start with the brew bash-5 shebang `#!/opt/homebrew/bin/bash`; never `mapfile` in a
  raw Bash-tool call; guard a non-empty list before any mutating expansion (CLAUDE.md hard rule).
- `.claude/settings.json` allow-rules use **relative paths only** (a `PostToolUse` `Edit|Write`
  hook rejects absolute paths there).
- Mechanism belongs in scripts, judgment in agents (repeatable-process principle); routing
  decisions get `route-verify` fixtures.
- Changed scripts pass `shellcheck` + `shfmt` + their `bats` suite + `script-review`; changed
  skills pass `skill-review`; changed markdown passes `markdownlint` + `check-doc-links.sh`.
- Zero-warnings discipline applies to lint gates: a `shellcheck`/`markdownlint` violation is a
  failure.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping + bot prerequisite | Clean tree; commit the design spec; file the identity anchor bug; record the human bot-account checklist |
| 1 | Bot identity + admin-bypass preflight | git author/committer + `gh` as `rvsrvs-reduced`; land-preflight asserts `login==bot && admin==false` |
| 2 | Master-push bypass removal | `block-master-push.sh` `PreToolUse` hook + narrowed push allow-list; refspec `bats` matrix |
| 3 | `plan-land-prep.sh` | Prospective version, additive INDEX fill, idempotent `Landed:` stamp, hardened `plan-log.sh`, branch squash |
| 4 | PR-create + orchestrator | `gh-pr-create` canonical title/body; `land-branch` merge-tail removed from Claude's path |
| 5 | `gh-pr-merge` split + post-merge tag | Claude-facing review-gate+STOP + orchestrator callers rewired off the merge; `plan-tag-on-merge.sh` (verify→assert→tag ref→cutover); reconcile-on-failure |
| 6 | Docs, PROJECT.md, CHANGELOG | Landing-model docs; CLAUDE.md never-push-master hard rule + bot identity; close `f8d04b6`/`8b0f94a` |
| 7 | Commit & Tag | Land-time computed patch tag (≥ `0.3.11`) via the new master-safe land itself |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Version-before-merge inversion | Land-time version was patched onto `master` after squash (direct push) | (a) keep post-merge patch; (b) compute prospective version on-branch and carry it in the squash | Compute prospective = max origin tag + declared bump on the branch; bake `Landed:`+INDEX+history into the squash; zero post-merge master edit |
| D2 | Non-admin bot identity as the enforcement keystone | Admin `rvsrvs` can bypass the `master` ruleset, so identity is a security control, not cosmetics | (a) local Claude author only (admin still bypasses); (b) dedicated non-admin bot; (c) CI bot | Dedicated non-admin bot `rvsrvs-reduced`; a land-preflight HALTs if the active identity is admin |
| D3 | Defense-in-depth master-push block | Identity alone could regress if `gh auth` drifts back to admin | (a) hook only; (b) allow-list only; (c) both | Ship both: `block-master-push.sh` `PreToolUse` hook AND narrowed push allow-list |
| D4 | Additive single-row INDEX fill (never whole-file regen) | `plan-index.sh` short-circuits every subcommand to a full `plan-project.sh index` regen once any `kind:plan` bug exists → dropped 28 file-only rows | (a) fully ignite the store first (`9bd5bc3`); (b) additive edit bypassing the regen short-circuit | Additive edit that never regenerates the whole file from a partial store; independent of store ignition |
| D5 | Claude never merges; bot pushes only the tag ref post-merge | Maintainer is the only party allowed to merge; Claude must not reach `master` | (a) Claude merges+tags; (b) CI auto-tags; (c) maintainer merges, bot pushes tag ref | Maintainer merges; bot verifies the merge (when told) and pushes only the annotated tag ref (ruleset-legal) |
| D6 | Reconcile-by-PR-update, never by master fixup | Prospective version can drift under rare contention | (a) direct master fixup; (b) update the PR / open a correction PR | Pre-merge drift → re-run `plan-land-prep.sh` to update the PR branch; post-merge drift → a correction PR; never a `master` push |

### D1 — Version-before-merge inversion

Under land-time versioning the concrete version is `max origin tag + declared bump`, which is
knowable **on the branch** before the merge — origin's tags don't change just because a PR is
open. `plan-land-prep.sh` computes that prospective version and stamps the `Landed:` header,
fills the INDEX row, and appends implementation history **on the branch**, so the maintainer's
squash carries them into `master` atomically. This deletes the entire class of post-merge
`master` edits (`f8d04b6`) — there is no longer anything to patch on after the merge except the
tag, which is not a branch push.

### D2 — Non-admin bot identity as the enforcement keystone

The `master` ruleset ("Linear History and PRs") is active, but a repo **admin** can bypass it.
Claude currently operates as `rvsrvs` (admin), so the ruleset is not actually a wall for Claude.
The fix is to make Claude act as a **non-admin** collaborator (`rvsrvs-reduced`) that _cannot_
bypass the ruleset and _cannot_ push to `master`. Identity here is a security boundary, not
attribution polish. A land-preflight makes this checkable: it asserts the active `gh` login is
the bot and the repo permission set reports `admin == false`, HALTing otherwise — the mechanical
proof the maintainer's "remove any bypass permissions" directive is satisfied.

### D3 — Defense-in-depth master-push block

Identity could silently regress (a `gh auth switch` back to the admin account). So the block is
layered: a `PreToolUse` hook `block-master-push.sh` (modelled on the proven `block-raw-build.sh`)
denies any `git push` whose refspec resolves to `master`, and the broad `Bash(git push*)`
allow-list entries are narrowed so a `master`-targeting push is never auto-approved. Either layer
alone stops the push; both together survive a single-point regression.

### D4 — Additive single-row INDEX fill

The 28-row wipe (`8b0f94a`) was not a fluke: `plan-index.sh`'s `gitbug_is_source()` returns true
as soon as _any_ `kind:plan` bug exists, and every subcommand then short-circuits to
`plan-project.sh index` — a wholesale regeneration from a store that is only 2-of-30 ignited,
silently dropping the 28 file-only rows. The land must never regenerate the whole INDEX from a
partial store. `plan-land-prep.sh` performs an **additive** edit of the single row for the
landing plan (writing the prospective tag URL in place), bypassing the regen short-circuit
entirely. This makes the land independent of store ignition — full-store reconciliation stays the
separate `9bd5bc3` plan.

### D5 — Claude never merges; bot pushes only the tag ref post-merge

The maintainer is the only party allowed to merge; Claude's land responsibility ends at a
merge-ready PR and it STOPs. After the maintainer merges, the bot — **when told the merge is
done** (it does not poll GitHub autonomously) — verifies the merge via `gh pr view --json
state,mergeCommit`, recomputes the actual version, and pushes the annotated tag ref (with the
`plan:` trailer) to the merge commit. A tag ref targets `refs/tags/*`, not `refs/heads/master`,
so the branch ruleset permits it without granting any `master` write.

### D6 — Reconcile-by-PR-update, never by master fixup

If a merge fails or the prospective version drifts, the correction never touches `master`
directly. Pre-merge: Claude re-runs `plan-land-prep.sh`, which recomputes the prospective version
and re-stamps/re-fills/re-squashes the existing PR branch. Post-merge (a parallel plan-final
landed in between, so the baked version is stale): `plan-tag-on-merge.sh` detects `actual !=
prospective`, opens a small correction PR for the `Landed:`/INDEX fix, and still pushes the tag
ref for the actual version. Rare in a solo repo, but handled without a direct push.

---

## Phase 0 — Housekeeping + bot-account prerequisite

### Goal

Confirm a clean tree on `wt/claude`, commit the design spec, file the identity anchor bug, and
record the human bot-account prerequisite checklist so Phase 1 has its inputs.

### Prerequisites

`0.3.10` (`2026-07-29-plan-dag-hardening-self-triage`) landed and tagged.

### Steps

1. Run the worktree pre-flight (`enforce-worktree-branch.sh --preflight --rebase`); HALT if non-zero.
2. `git status` — confirm the only additions are this plan file, its INDEX row, and the staged
   design spec `docs/specs/2026-07-29-scripted-master-safe-pr-landing-design.md`. Commit them.
3. Confirm the max tag: `git tag --sort=-v:refname | head -1` == `0.3.10`.
4. File the identity anchor bug via `/log-bug`: "Claude commits under its own bot identity
   (`rvsrvs-reduced`), not the maintainer's" (`kind:bug`, `priority:high`), and note it is closed by
   this plan.
5. Record the **human prerequisite checklist** (the maintainer performs these; Claude cannot):
   create the GitHub account `rvsrvs-reduced`, add it as a **write (not admin)** collaborator on
   `rvsrvs/InductiveKeyPaths`, and provision its auth (token or SSH) in this environment.

### Checklist

- [x] Worktree pre-flight passed on `wt/claude`
- [x] Design spec committed; working tree clean apart from this plan's own files
- [x] Max tag is `0.3.10`
- [x] Identity anchor bug filed (`priority:high`) and referenced by this plan
- [x] Human bot-account prerequisite checklist recorded (account + write-collaborator + auth)
- [x] `markdownlint` clean on the committed spec + plan

---

## Phase 1 — Bot identity + admin-bypass preflight

### Goal

Configure git and `gh` so Claude commits and opens PRs as the non-admin bot `rvsrvs-reduced`, and
add a land-preflight that mechanically proves Claude has no `master`-bypass permission.

### Interfaces

- **Consumes:** the bot account + auth from Phase 0's human prerequisite; `enforce-worktree-branch.sh` (the existing preflight entry point).
- **Produces:** a repo-local identity config step (git `author`/`committer` = bot; `gh` authenticated as bot); a land-preflight assertion (`login == rvsrvs-reduced` AND repo `permissions.admin == false`) that HALTs otherwise.

### Prerequisites

Phase 0 checklist all `[x]`, including the human bot-account prerequisite (account exists, is a
write collaborator, and auth is provisioned). If the account is not yet ready, this phase HALTs
with the prerequisite message; Phases 2–3 are independent and may proceed first.

### Steps

1. Set the repo-local commit identity to the bot: `git config user.name rvsrvs-reduced` and its
   GitHub-linked noreply email (documented in the skill so it is reproducible), so **commits**
   attribute to the bot. Do not touch global git config.
2. Point `gh` at the bot credential so **PRs** attribute to the bot; document the
   `gh auth`/token setup in the owning skill.
3. Add a land-preflight assertion (a small script, e.g. `.claude/scripts/assert-bot-identity.sh`,
   or an extension of `enforce-worktree-branch.sh`) that reads `gh api user --jq .login` and the
   repo `permissions.admin` for the active identity and HALTs unless login == the bot AND admin ==
   false.
4. Add `bats` coverage: the assertion passes for a non-admin bot fixture and HALTs for an admin
   fixture.

### Checklist

- [x] Repo-local git `author`/`committer` == `rvsrvs-reduced` (commits attribute to the bot) — set via `git config --local user.name/user.email` with the account's uid-based noreply email (`310730485+rvsrvs-reduced@users.noreply.github.com`); the account is a **write-only** collaborator (`permissions.admin == false`, verified)
- [x] `gh` authenticated as the bot (PRs attribute to the bot) — active `gh` identity is `rvsrvs-reduced`; verified end-to-end by `assert-bot-identity.sh` (login == bot AND admin == false → "Safe to land")
- [x] Land-preflight asserts `login == rvsrvs-reduced` AND `permissions.admin == false`; HALTs otherwise
- [x] Verified by — `bats` cases: non-admin bot passes, admin identity HALTs
- [x] `shellcheck` clean; `shfmt -d` no diff on changed scripts
- [x] `script-review` run on changed scripts

---

## Phase 2 — Master-push bypass removal

### Goal

Make a `git push` to `master` impossible from Claude's tools: add a `PreToolUse` hook that denies
`master`-targeting pushes and narrow the broad push allow-list.

### Interfaces

- **Consumes:** the `block-raw-build.sh` hook pattern (deny/allow JSON on stdin); `.claude/settings.json` `PreToolUse` `Bash` matcher and push allow-list entries (lines 35–36).
- **Produces:** `.claude/hooks/block-master-push.sh`; a second `PreToolUse`/`Bash` hook command registered; narrowed push allow-list (relative paths only).

### Prerequisites

Phase 0 checklist all `[x]` (independent of Phase 1).

### Steps

1. Create `.claude/hooks/block-master-push.sh` (brew bash-5): read the hook JSON on stdin, and if
   `.tool_input.command` is a `git push` whose refspec resolves to `master`
   (`:master`, `HEAD:master`, `origin … master`, `--force`/`-f` variants, `refs/heads/master`),
   emit the `permissionDecision:"deny"` block; otherwise `exit 0`.
2. Register it as a second command under the existing `PreToolUse` `Bash` matcher in
   `.claude/settings.json` (relative path via `$CLAUDE_PROJECT_DIR`, mirroring `block-raw-build.sh`).
3. Narrow the push allow-list entries (lines 35–36) so a `master`-targeting push is never
   auto-approved; keep worktree-branch and tag pushes allowed. Relative paths only.
4. Add a `bats` refspec matrix asserting the deny/allow decision for the full set of push forms.

### Checklist

- [x] `block-master-push.sh` denies every `master`-targeting push form; allows `wt/*` branch and tag pushes
- [x] Hook registered under the `PreToolUse` `Bash` matcher (relative path); `block-raw-build.sh` still active
- [x] Push allow-list narrowed; no `master` push auto-approved; relative paths only (PostToolUse guard passes)
- [x] Verified by — `bats` refspec matrix (deny: `HEAD:master`, `:master`, `origin master`, force variants; allow: `wt/claude`, tag refs)
- [x] `shellcheck` clean; `shfmt -d` no diff
- [x] `script-review` run on the hook

---

## Phase 3 — `plan-land-prep.sh`

### Goal

Deliver the scripted, on-branch PR preparation: resolve plan+final phase explicitly, compute the
prospective version, stamp `Landed:`, fill the INDEX row additively, append implementation
history, and squash the branch into one reviewable commit.

### Interfaces

- **Consumes:** `next-version.sh` (`--bump` → prospective `VERSION_TAG`); `plan-final-tag.sh --stamp-landed` (idempotent `Landed:` writer); `plan-log.sh` (implementation-history append); the plan's declared `> **Release:**` kind. The additive INDEX-row edit is performed **in-place inside `plan-land-prep.sh`** (reusing only the INDEX row shape, not the `plan-index.sh` CLI — its `gitbug_is_source()` short-circuits every subcommand to a full `plan-project.sh` regen once any `kind:plan` bug is ignited, so the CLI's additive single-row path is unreachable in the current store; see D4).
- **Produces:** `.claude/skills/.../plan-land-prep.sh`; a single reviewable squash commit on the branch with `Landed:` + INDEX + history baked in; an emitted diff summary + the prospective version for the PR body.

### Prerequisites

Phase 0 checklist all `[x]`. (Uses `next-version.sh`/`plan-final-tag.sh` as-is; the INDEX row is edited in-place, not via the `plan-index.sh` CLI — see Interfaces and D4.)

### Steps

1. Resolve the plan label + final phase **explicitly** from plan state (no PR-title parse); accept
   them as arguments so nothing downstream parses free text (kills the `9bdba6a` class).
2. Compute the prospective version via `next-version.sh --bump <release-kind>` (read the kind from
   the plan's `> **Release:**` header).
3. Stamp `> **Landed:** X.Y.Z` via `plan-final-tag.sh --stamp-landed --plan <label> --version <prospective>` (idempotent).
4. Fill the plan's `plans/INDEX.md` row **additively** with the prospective tag URL — a single-row
   in-place edit that never triggers `plan-index.sh`'s whole-file regen (D4).
5. Append implementation history via a **hardened** `plan-log.sh` anchor that also matches the
   `Plan (short title) · Phase N` commit-subject form (fixes the silent 0-commits no-op).
6. Squash the branch into one reviewable commit and emit the single-diff summary + the prospective
   version for the PR body. Idempotent and re-runnable (so D6's pre-merge reconcile just re-runs it).
7. Add `bats` coverage: prospective compute, additive INDEX edit (does not drop other rows),
   idempotency, hardened `plan-log.sh` anchor.

### Checklist

- [x] Plan label + final phase resolved explicitly and passed as arguments (no title parse)
- [x] Prospective version = `next-version.sh --bump <kind>`; `Landed:` stamped idempotently
- [x] INDEX row filled **additively** — Verified by a `bats` case asserting no other row is dropped when only 2-of-N plans are in the store
- [x] `plan-log.sh` anchor hardened — Verified by a `bats` case matching the `Plan (short title) · Phase N` subject form
- [x] Branch squashed to one reviewable commit; script idempotent on re-run
- [x] `shellcheck` clean; `shfmt -d` no diff; `script-review` run

---

## Phase 4 — PR-create + orchestrator

### Goal

Make `gh-pr-create` emit a canonical, explicitly-keyed plan-final title/body (no free-text parse
downstream), and remove the merge tail from `land-branch` so Claude's orchestrated path ends at a
merge-ready PR.

### Interfaces

- **Consumes:** `gh-pr-create/SKILL.md` (Step 3 title/body draft); `land-branch/SKILL.md` (Step 4 merge invocation).
- **Produces:** a canonical plan-final PR title + a body noting the prospective version and "merge is the maintainer's action"; a `land-branch` that STOPs at review-clean instead of merging.

### Prerequisites

Phase 3 checklist all `[x]` (the PR body reports the prospective version `plan-land-prep.sh` computed).

### Steps

1. Update `gh-pr-create` Step 3 to title the PR in the canonical explicit plan-final form and to
   state the prospective version + "merge is the maintainer's action" in the body.
2. Update `land-branch` to remove Step 4's `gh-pr-merge` merge invocation from Claude's path,
   ending at "review clean → ready for your merge" (keep the pause/resume flags coherent).
3. Confirm the two skills this phase edits — `land-branch` and `gh-pr-create` — contain no merge
   invocation and no `master` push (grep sweep over just those two). The `gh-pr-merge` skill body
   still merges, and its orchestrator callers (`plan-implement`, `phase-implement`, `gh-pr-review`)
   still route into it; collapsing `gh-pr-merge` to a review-gate+STOP and rewiring those callers
   (plus retiring the now-dangling `--pause-before-merge` flag left by this phase's `land-branch`
   edit) is Phase 5's scope, verified by that phase's cross-skill grep sweep.

### Checklist

- [x] `gh-pr-create` emits the canonical plan-final title + prospective-version body; nothing parses a free-text title
- [x] `land-branch` ends at a merge-ready PR; no merge invocation in Claude's path
- [x] `land-branch` and `gh-pr-create` (the two skills this phase edits) contain no merge invocation or `master` push (grep sweep over those two clean); the `gh-pr-merge` collapse + caller rewiring (`plan-implement`/`phase-implement`/`gh-pr-review`) + dangling `--pause-before-merge` cleanup are Phase 5's
- [x] `markdownlint` clean; `check-doc-links.sh` passes
- [x] `skill-review` run on `gh-pr-create` and `land-branch`

---

## Phase 5 — `gh-pr-merge` split + post-merge tag

### Goal

Reduce the Claude-facing `gh-pr-merge` to a review-gate + STOP, and deliver `plan-tag-on-merge.sh`
— the bot's post-merge step that verifies the maintainer's merge, asserts the actual version
matches the prospective one, pushes only the annotated tag ref, and runs the store cutover — plus
the reconcile-on-failure paths.

### Interfaces

- **Consumes:** `gh-pr-merge/SKILL.md` Steps 3–6 (detection, squash-merge, resync, tag, direct push); the orchestrator callers that route into `gh-pr-merge` — `plan-implement/SKILL.md` (final-phase push/PR/merge section + `PAUSE_BEFORE_MERGE` branch), `phase-implement/SKILL.md` (`/land-branch` flag list + pipeline description), `gh-pr-review/SKILL.md` (the "Run `/gh-pr-merge` to land this PR" advice); `gh pr view --json state,mergeCommit`; `next-version.sh`; `tag-release.sh` (tag-ref push + `plan:` trailer + collision retry); `plan-cutover.sh`.
- **Produces:** a Claude-facing `gh-pr-merge` collapsed to review-gate + STOP; the three callers rewired to end at a merge-ready PR (no `/gh-pr-merge` merge invocation; the now-dangling `--pause-before-merge`/`PAUSE_BEFORE_MERGE` references retired to match the Phase 4 `land-branch` edit); `.claude/skills/.../plan-tag-on-merge.sh`; the D6 reconcile paths.

### Prerequisites

Phases 1–4 checklists all `[x]` (identity/preflight, bypass block, prep script, PR-flow changes).

### Steps

1. Collapse the Claude-facing `gh-pr-merge` to: run `gh-pr-review` gate → **STOP** at "Ready for
   your merge." Remove Steps 4–6 (squash-merge, resync, tag, `git push origin HEAD:master`) from
   Claude's path. Then rewire the orchestrator callers off the merge so the STOP model is
   consistent end-to-end: `plan-implement/SKILL.md` (final-phase section ends at review-clean →
   STOP for the maintainer's merge; drop the `/gh-pr-merge` invocation and the `PAUSE_BEFORE_MERGE`
   branch), `phase-implement/SKILL.md` (drop `--pause-before-merge` from the `/land-branch` flag
   list and correct the pipeline description — `land-branch` no longer merges), and
   `gh-pr-review/SKILL.md` (replace the "Run `/gh-pr-merge` to land this PR" advice with "the PR is
   merge-ready; the maintainer merges — Claude never merges or pushes `master`"). This also retires
   the dangling `--pause-before-merge` references left by the Phase 4 `land-branch` edit.
2. Create `plan-tag-on-merge.sh` (brew bash-5): verify the PR is merged
   (`gh pr view --json state,mergeCommit`), fetch, recompute the actual version via
   `next-version.sh`, **assert `actual == prospective`**, push the annotated tag ref via
   `tag-release.sh` (retaining its collision retry + `plan:` trailer), then run `plan-cutover.sh`.
   It pushes only a tag ref — never a branch.
3. Implement D6 reconcile: pre-merge drift → re-run `plan-land-prep.sh` to update the PR branch;
   post-merge drift (`actual != prospective`) → open a correction PR for the `Landed:`/INDEX fix
   and still tag the actual version. Never a `master` push.
4. Add `bats`/`route-verify` coverage: merged-state gate, `actual == prospective` assertion, the
   drift → correction-PR branch, and confirm the tag path pushes only a tag ref.

### Checklist

- [x] Claude-facing `gh-pr-merge` is review-gate + STOP; Steps 4–6 removed from Claude's path
- [x] Orchestrator callers rewired to the STOP-at-merge-ready model (`plan-implement`, `phase-implement`, `gh-pr-review` no longer invoke `/gh-pr-merge` to merge; dangling `--pause-before-merge`/`PAUSE_BEFORE_MERGE` retired) — Verified by a cross-skill grep sweep: no skill instructs Claude to merge or push `master`
- [x] `plan-tag-on-merge.sh` verifies the merge, asserts `actual == prospective`, pushes only the annotated tag ref (with `plan:` trailer), then runs `plan-cutover.sh`
- [x] Verified by — `bats` matrix (`plan-tag-on-merge.bats`): merged-gate, `actual==prospective` assert, drift→correction-PR branch, tag-ref-only push. No JS route function was added (the branch decision lives inline in the bash script), so `route-verify` is N/A; the bats matrix is the branch-contract surface.
- [x] Reconcile paths never push to `master` (grep sweep + refspec assertion — the `assert_all_pushes_are_tag_refs` bats check records every push refspec and rejects any `master` target)
- [x] `shellcheck` clean; `shfmt -d` no diff (`-i 4 -ci`, the repo convention); `script-review` run — PASS, no Must/Should-fix
- [x] `skill-review` run on `gh-pr-merge` — PASS (fixed the SDO third-person description + the newly-unreferenced `plan-final-tag.sh` resource note)

---

## Phase 6 — Docs, PROJECT.md, CHANGELOG

> **Title note:** the plan template names the second-to-last phase "Exports, Docs, CHANGELOG".
> This is a tooling/meta plan with no Swift public-API exports, so the tooling-plan template
> permits the domain-appropriate rename — no "Exports" section applies. Not template drift.

### Goal

Update project documentation and the mechanism/skill tables, record the never-push-master hard
rule and bot identity in CLAUDE.md, add the CHANGELOG entry, and close the resolved bugs.

### Interfaces

_No Consumes/Produces block — this is a docs-only phase that consumes no scripts and produces no
new interface, mirroring the template's Docs phase. Intentional omission, not drift (the only
numbered phase without an Interfaces block)._

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. Add a CLAUDE.md **hard rule**: Claude/the bot must never push to `master` and never merge; only
   the maintainer merges; Claude commits as `rvsrvs-reduced`. Keep CLAUDE.md a ≤100-line map (note
   the pre-existing over-length bug `f4f3fc5` if relevant; do not worsen it).
2. Update `.claude/PROJECT.md`: the new master-safe land model, `plan-land-prep.sh`,
   `plan-tag-on-merge.sh`, `block-master-push.sh`, and the identity preflight in the mechanism /
   skill tables.
3. Update skill bodies changed by Phases 1–5 (`gh-pr-create`, `gh-pr-merge`, `land-branch`, and
   any new skill) via `skill-creator` where descriptions change.
4. Run `/context-review`; resolve all Must-fix items (skill descriptions WHEN-only).
5. Sweep CLAUDE.md for stale references left by Phases 1–5 (the new skills/scripts and the
   `gh-pr-create`/`gh-pr-merge`/`land-branch` merge-tail removal), following the 0.3.9 land
   precedent (CHANGELOG stale-reference sweep). Review the CLAUDE.md reference-document overview
   table for the new design spec (`docs/specs/2026-07-29-scripted-master-safe-pr-landing-design.md`)
   — add it or mark it explicitly N/A if a plan-local spec does not belong in that table.
6. Add a CHANGELOG entry per phase; update the Evolution progress table.
7. Close bugs `f8d04b6` and `8b0f94a` (and the identity anchor bug) with the landing commit
   reference; note `9bdba6a` was already closed.

### Checklist

- [x] CLAUDE.md carries the never-push-master + never-merge + bot-identity hard rule; stays a map
- [x] PROJECT.md mechanism/skill tables reflect the new land model and scripts
- [x] Changed skills updated; `skill-review` clean on every changed skill — N/A this phase: no skill body or description changed in Phase 6 (bodies changed in Phases 1–5; descriptions stay accurate, `gh-pr-merge`'s was already rewritten in Phase 5)
- [x] `/context-review` run; all Must-fix items resolved — Minor drift, sole finding the pre-existing CLAUDE.md over-length (`f4f3fc5`); no new Must-fix
- [x] CLAUDE.md swept for stale references from Phases 1–5 (new skills/scripts + merge-tail removal); none remain (AGENTS.md `gh-pr-merge`/`land-branch` rows also swept)
- [x] CLAUDE.md reference-document overview table reviewed for the new design spec — marked **N/A** (that table lists project-wide foundational references, not per-plan specs; the spec is cross-referenced from the plan body)
- [x] CHANGELOG per-phase entries added; Evolution table advanced
- [x] Bugs `f8d04b6`, `8b0f94a`, and the identity anchor (`3992224`) closed with the landing reference
- [x] `markdownlint` clean; `check-doc-links.sh` passes; `check-agents-claude-sync.sh` passes if CLAUDE.md/AGENTS.md touched

---

## Phase 7 — Commit & Tag

### Goal

Land the plan with a land-time-computed patch version tag (≥ `0.3.11`) — dog-fooding the new
master-safe land: Claude prepares the PR, the maintainer merges, and the bot pushes the tag ref.

### Prerequisites

Phase 6 checklist all `[x]`.

### Steps

1. `git status` — confirm the working tree is clean.
2. Run `plan-land-prep.sh` (prospective patch version ≥ `0.3.11`; not hard-coded, `0.3.10` is
   taken): stamps `Landed:`, fills the INDEX row additively, appends history, squashes the branch.
3. Review the single diff; open the PR via `gh-pr-create` (canonical title, prospective-version
   body); pass `gh-pr-review`; **STOP** for the maintainer's merge.
4. After the maintainer merges, run `plan-tag-on-merge.sh`: assert `actual == prospective`, push
   the annotated tag ref (with `plan:` trailer), run `plan-cutover.sh`. Confirm the tag is on the
   master merge commit and `plans/INDEX.md` reflects the version.

### Checklist

- [ ] Working tree clean
- [ ] `plan-land-prep.sh` stamped `Landed:` + filled INDEX additively on the branch; single reviewable squash commit
- [ ] PR opened with canonical title + prospective version; `gh-pr-review` clean; STOPPED for the maintainer's merge (Claude did not merge)
- [ ] Version computed at land (patch bump ≥ `0.3.11`); not hard-coded
- [ ] After merge: bot pushed only the annotated tag ref (`plan:` trailer) on the master merge commit; nothing pushed to `master`
- [ ] `plans/INDEX.md` Version column reflects the landed tag

---

## Open Questions

- **Identity-setup home:** should the git/`gh` bot-identity configuration and the admin-bypass
  preflight live in a new dedicated skill/script, or extend `enforce-worktree-branch.sh` (already
  the mandatory pre-flight entry point)? Phase 1 leans toward a small standalone
  `assert-bot-identity.sh` invoked by the preflight; `/plan-review` should confirm.
- **`plan-log.sh` anchor home:** keep the hardened anchor in `plan-archive/scripts` (its current
  owner) or co-locate it with `plan-land-prep.sh`? Design spec §9 left this open; default is to
  keep it in `plan-archive/scripts` and call it.
- **Correction-PR automation depth (D6 post-merge drift):** should `plan-tag-on-merge.sh` open the
  correction PR fully automatically, or stop and hand the maintainer a prepared branch? Contention
  is rare in a solo repo, so a prepared-branch + STOP may be enough; confirm during `/plan-review`.

---

## Implementation History

- `d773e1a` Plan 2026-07-29-scripted-master-safe-pr-landing · Phase 0 — Housekeeping + bot-account prerequisite
- `b5fee20` Plan 2026-07-29-scripted-master-safe-pr-landing · Phase 1 — Bot identity + admin-bypass preflight
- `dd99dd6` Plan 2026-07-29-scripted-master-safe-pr-landing · Phase 2 — Master-push bypass removal
- `494df09` Plan 2026-07-29-scripted-master-safe-pr-landing · Phase 3 — plan-land-prep.sh
- `7061363` Plan 2026-07-29-scripted-master-safe-pr-landing · Phase 4 — PR-create + orchestrator
- `9bf2567` Plan 2026-07-29-scripted-master-safe-pr-landing · Phase 1 — complete live bot switch + rename to rvsrvs-reduced
- `6cebf69` Plan 2026-07-29-scripted-master-safe-pr-landing · Phase 5 — gh-pr-merge split + post-merge tag
- `42592d6` Plan 2026-07-29-scripted-master-safe-pr-landing · Phase 6 — Docs, PROJECT.md, CHANGELOG
