# Portable Pack Deployment to User Scope

> **Release:** patch
> **Landed:** 0.4.23
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

The portability-enforcement plan makes every skill, workflow, and shared script **provably
movable** — it derives an effective scope, verifies an optional `portable` contract, and proves
the dependency closure — but it deliberately stops at "portable in place." This plan delivers the
missing half: a **deployment mechanism that materializes the portable-closure set into user
scope** (`${CLAUDE_CONFIG_DIR:-$HOME/.claude}`), idempotently and reproducibly, driven by the
enforcement classifier so the deployed set can never drift from the verified truth.

Direction is one-way: the InductiveKeyPath repo `.claude/` is the **source of truth** (where the
tooling is authored and gated); `~/.claude` (git-controlled) is a **deployed consumer**. A single
`portable-pack` skill enumerates the portable set from `check-portability.sh`, copies each
artifact to its user-scope home (bundled scripts travel inside their skill; shared scripts go to
`~/.claude/scripts/`; workflows only if the enforcement plan's loadability spike said they load),
stamps provenance, and offers `--dry-run` / `--verify` so the deploy is auditable and drift is
caught rather than silent.

| Concern | Prior plan (enforcement) end state | This plan end state |
|---|---|---|
| Identify movable set | `check-portability.sh` classifies one target; `portable:` / `# portability:` declared + closure-checked | `check-portability.sh --list-portable` emits the whole portable-closure set as a machine-readable manifest |
| Move skills | resolution correct in place; nothing copied to user scope | `portable-pack deploy` copies portable skills (bundled scripts included) into `~/.claude/skills/` |
| Move shared scripts | consumers resolve via `${CLAUDE_CONFIG_DIR}`; script not present there | portable shared scripts deployed to `~/.claude/scripts/`; closure resolves at user scope |
| Move workflows | contingent on the enforcement plan's Phase 5 spike | deployed iff the spike proved user-scope loadability; else deterministic tier only, recorded |
| Drift / provenance | n/a | provenance stamp in `~/.claude`; `deploy --verify` flags any divergence from source |
| Deferred | — | bidirectional sync (edits in `~/.claude` flowing back); scheduled/auto deploy; making `~/.claude` the canonical source |

Explicit regression contract — these must remain true after this plan:

- The InductiveKeyPath repo's own project-scoped skills, workflows, and scripts keep working
  in-repo, unchanged; the source tree is read, never rewritten, by deployment.
- The enforcement tooling (classifier, `portability` rule family, signals) is consumed, not
  modified.
- `~/.claude`'s already-tracked artifacts (`project-*`, `skill-creator`) keep working; a deploy
  overwrites them with byte-identical source (idempotent), never a divergent copy.
  _(Verified by: Phase 2 `.claude/skills/portable-pack/tests/deploy.bats` — re-run byte-identical no-op assertion)_
- Point-Free `pfw-*` symlinks and every ephemeral/secret path in `~/.claude` (`settings.json`,
  `projects/`, caches) are never touched — deploy writes only manifest artifacts.
  _(Verified by: Phase 2 `.claude/skills/portable-pack/tests/deploy.bats` — write-scope fence assertion)_
- Claude Code's native location-based scope resolution is unchanged.

---

- Re-litigating enforcement. The classifier, declarations, and closure check are owned by the
  prior plan; this plan only _consumes_ them.
- Making `~/.claude` the canonical source. Source of truth stays the InductiveKeyPath repo;
  `~/.claude` is a reproducible deployment target.
- Bidirectional sync. Edits are made in source and re-deployed; out-of-band edits in `~/.claude`
  are reported as drift by `--verify`, not merged back.
- Scheduled or hook-triggered auto-deploy. Deployment is an explicit, re-runnable command; a CI
  `--verify` check is an Open Question, not built here.
- Deploying project-bound artifacts, or extracting the portable pack into a standalone third
  repository (revisit only if a third consumer appears).

---

| Risk | Likelihood | Mitigation |
|---|---|---|
| Enforcement plan not landed → classifier/declarations absent | Med | Phase 0 hard-gates on the prior plan being all `[x]` and `check-portability.sh --list-portable` existing; HALT otherwise |
| Deploy overwrites a user's local `~/.claude` edits | Med | `--dry-run` + `--verify` first; provenance stamp; documented "edit in source, re-deploy" discipline; deploy touches only manifest paths |
| Workflows deployed but do not load at user scope | Med | Phase 3 is gated on the prior plan's Phase 5 spike result; if not loadable, only the deterministic tier deploys |
| A closure-green artifact still breaks at user scope (missed dep kind) | Low | Phase 2 smoke test: deploy into a temp `CLAUDE_CONFIG_DIR` and run a portable skill's deterministic path end-to-end |
| Secret/ephemeral leakage into `~/.claude` git | Low | Deploy writes only manifest artifacts; `~/.claude/.gitignore` whitelist already excludes secrets; a Phase 2 assertion refuses to write outside `skills/`, `scripts/`, `workflows/` |
| Source ↔ deployed divergence over time | Med | `deploy --verify` diff + provenance reconciliation; documented re-run flow |

---

One line each — invariants every phase must respect:

- **Bash-5 only** (`#!/opt/homebrew/bin/bash`); every script `shellcheck`-clean and `shfmt`-clean.
- **Deploy is idempotent** — a re-run with an unchanged source is a no-op (byte-identical target).
- **Manifest-driven** — the deployed set is exactly `check-portability.sh --list-portable`; no
  hand-maintained artifact list.
- **Write-scope fence** — deploy writes only under `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/{skills,scripts,workflows}/`; never `settings*.json`, `projects/`, caches, or `pfw-*`.
- **Respect `${CLAUDE_CONFIG_DIR}`** — target root is the env var, defaulting to `$HOME/.claude`.
- Skill `description:` fields stay WHEN-only, third person, ≤ 500 chars (`/context-review`).

> **Phase gate (non-Swift).** This plan writes no Swift. Each phase substitutes the gate matching
> its artifact: **scripts** → `shellcheck` + `shfmt` + `/script-review` + its `bats` suite;
> **skills/markdown** → `/markdown-review` + `/skill-review` (+ `/context-review` when
> `description:`/CLAUDE.md changed). Every implementation phase additionally ends with the deploy
> tool at its expected state (`--dry-run`/`--verify` green in a temp `CLAUDE_CONFIG_DIR`).
>
> **Judge-exempt phases (closed list):** Phase 0 (Housekeeping), Phase N-1 (Exports/Docs/CHANGELOG),
> and Phase N (Commit & Tag) are unconditionally exempt. Any other phase may declare
> `> Judge: exempt — …` _only_ when its correctness predicates are mechanically verified by
> another **named** phase's tests — name that phase in the exemption note.

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | One-way deploy; IKP source, `~/.claude` target | Portable pack authored + gated in IKP; `~/.claude` is git-controlled but not the gate | Author-in-place in `~/.claude`; standalone pack repo; one-way deploy from IKP | One-way copy IKP → `~/.claude`; `~/.claude` is a reproducible deployment, not the source |
| D2 | Manifest-driven, not hand-listed | A separate artifact list would drift from the enforcement truth | Hand-maintained list; classifier-derived manifest | `check-portability.sh --list-portable` is the single enumeration source the deploy consumes |
| D3 | Deploy is a `portable-pack` skill wrapping the classifier | Discoverability + reuse of the plan-1 tooling | Bare script; dedicated skill | `portable-pack` skill (project-scoped) with `deploy`/`verify`/`dry-run` over the manifest |
| D4 | Drift caught by `--verify` + provenance; no bidirectional sync | Two copies can diverge silently | Bidirectional merge; verify-only guard | One-way + `--verify` diff + provenance stamp; out-of-band `~/.claude` edits reported, not merged |
| D5 | Workflows deploy only if the enforcement spike proved loadability | User-scope workflow discovery is the plan-1 open question | Always deploy; gate on spike | Gate on the prior plan's Phase 5 result; else deterministic tier only |

The portable artifacts are authored and gated inside the InductiveKeyPath repo (the enforcement
rule family, `check-portability.sh`, `/skill-review`, `/script-review` all live there). Making
`~/.claude` a second authoring home would split the source of truth and re-introduce drift. So
deployment is strictly one-way: the repo is read, `~/.claude` is written. Re-running the deploy
after a source change re-syncs; nothing authored only in `~/.claude` is treated as canonical.

```text
IKP .claude/  ──(portable-pack deploy, manifest-driven)──▶  ${CLAUDE_CONFIG_DIR:-$HOME/.claude}/
   (source of truth, gated)                                  (deployed, reproducible, git-tracked)
```

A hand-maintained "these are the portable ones" list would immediately drift from the classifier.
The deploy consumes `check-portability.sh --list-portable`, which emits exactly the
`portable`-declared, closure-green set. If an artifact loses its portability (a project-bound dep
creeps in), it silently drops out of the next deploy — the manifest _is_ the enforcement truth.

Packaging deploy/verify as a `portable-pack` skill makes it invocable (`/portable-pack deploy`),
keeps its own resources resolved by the plan-1 rules (it is itself a project-scoped artifact that
must pass the gate), and reuses `check-portability.sh` rather than re-deriving scope.

```text
/portable-pack deploy   [--dry-run] [--verify] [--config-dir <path>]
```

`--verify` diffs each deployed artifact against its source and reports divergence (missing, stale,
or locally edited). A provenance file in `~/.claude` records the source commit of the last deploy,
so "what is deployed and from where" is always answerable. Bidirectional sync (flowing `~/.claude`
edits back to the repo) is out of scope — the discipline is edit-in-source, re-deploy.

The prior plan's Phase 5 spike resolves whether the harness loads a user-scope workflow. This
plan reads that recorded result: if loadable, workflows are deployed to `~/.claude/workflows/`; if
not, only `skill-review`'s deterministic tier is deployed and the fan-out is documented as
project-only, exactly as the prior plan's D5 contingency prescribes.

---

The spanning invariant is **the deployed set equals the verified-portable closure, always**. Every
mechanism here is subordinate to that: the manifest is the classifier's output (not a copy), the
deploy is idempotent (so the target is a pure function of the source), and `--verify` plus
provenance make any deviation observable. Deployment adds no new notion of portability — it is a
faithful projection of the enforcement plan's truth onto user scope.

---

| Goal / requirement | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| Enforcement landed before deploy | 0 | hard-gate on prior plan `[x]` + classifier present | Phase 0 checklist; HALT otherwise |
| Portable set is machine-enumerable | 1 | `--list-portable` batch mode + manifest format | bats: manifest = portable-closure set; excludes project-bound |
| Skills + shared scripts move to user scope | 2 | `portable-pack deploy` into `${CLAUDE_CONFIG_DIR}` | bats: temp-dir deploy reproduces manifest; re-run no-op |
| Deploy is safe + auditable | 2 | `--dry-run`, `--verify`, write-scope fence, provenance | bats: fence rejects out-of-scope writes; verify detects drift |
| End-to-end portability holds | 2 | smoke test in temp `CLAUDE_CONFIG_DIR` | a deployed portable skill's deterministic path runs green |
| Workflows handled per spike | 3 | read spike result; deploy or record contingency | smoke/load check or recorded contingency |
| Drift never silent | 4 | `--verify` + provenance reconciliation; documented re-run | bats: verify non-zero on introduced drift |

---

## Phases at a Glance

| Phase | Status |
|---|---|
| phase-0 | [x] complete |
| phase-1 | [x] complete |
| phase-2 | [x] complete |
| phase-3 | [x] complete |
| phase-4 | [x] complete |
| phase-5 | [x] complete |
| phase-6 | [x] complete |

---

## Phase `phase-0` — [x]

> **Depends on:** _none (root)_

Confirm the enforcement prerequisite is met and the starting state is clean.

Dedicate one worktree slot for this plan and run all phases in that slot; Plan `2026-08-10-portability-enforcement-and-skill-workflow-script-scoping` **landed**.

> Judge: exempt — housekeeping phase has no testable unit beyond the gate itself.

1. Run the branch gate: `/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight --rebase`
2. **Hard prerequisite:** confirm the enforcement plan is all `[x]` in `plans/INDEX.md` and that
   `.claude/skills/skill-review/scripts/check-portability.sh` exists (single-target mode; the
   `--list-portable` batch mode is Phase 1's deliverable and will not be present yet).
   If either is missing → **HALT**; this plan cannot proceed without it.
3. Note any open P1/P2 bugs affecting scope; record in the phase commit message.

- [x] Branch gate green; working tree clean
- [x] Enforcement plan all `[x]`; `check-portability.sh` present (single-target mode; `--list-portable` is Phase 1's deliverable)
- [x] Open P1/P2 blockers reviewed; none block this plan's scope
- [x] No annotated release tag created in this phase (tags are assigned at land)

---

## Phase `phase-1` — [x]

> **Depends on:** phase-0

Emit the portable-closure set as a machine-readable manifest and settle the deployment model.

- **Consumes:** `check-portability.sh` (single-target classification) from the enforcement plan.
- **Produces:** a `--list-portable` batch mode on `check-portability.sh` emitting a manifest
  (artifact kind, source path, target user-scope path) for the full portable closure;
  `docs/specs/2026-08-10-portable-pack-deployment-design.md` capturing D1–D5, the manifest format,
  the write-scope fence, and the provenance-stamp format.

Phase 0 checklist all `[x]`.

- `.claude/skills/skill-review/tests/list-portable.bats`: `--list-portable` over a fixture tree lists exactly the
  `portable`-declared, closure-green artifacts and **excludes** every project-bound one and every
  `pfw-*` entry.
- `.claude/skills/skill-review/tests/list-portable.bats`: each manifest row maps a source path to the correct
  `skills/` \| `scripts/` \| `workflows/` target path.

> These bats cases must fail (RED) before `--list-portable` exists and pass (GREEN) after.

1. Write the failing bats fixtures/cases first (RED); commit them.
2. Implement `--list-portable`: reuse the derivation logic; emit one row per portable artifact
   with kind, source path, and computed target path; refuse to list anything project-bound.
3. Verify `--list-portable` runs clean; record the baseline portable-artifact count
   (`check-portability.sh --list-portable | wc -l`) in the commit message — this is the set
   Phase 2 will deploy.
4. Author the design doc: manifest schema, target-path rules (bundled scripts travel with the
   skill; shared scripts → `scripts/`; workflows → `workflows/`), write-scope fence, provenance
   file format.

- [x] `--list-portable` emits the full portable-closure manifest; excludes project-bound + `pfw-*`
- [x] Manifest maps each source to its correct user-scope target path
- [x] Baseline portable-artifact count recorded in the Phase 1 commit message
- [x] `docs/specs/2026-08-10-portable-pack-deployment-design.md` records D1–D5 + formats
- [x] `bats` green; `shellcheck` + `shfmt` clean; `/script-review` on `check-portability.sh`
- [x] `/markdown-review` clean on the design doc

---

## Phase `phase-2` — [x]

> **Depends on:** phase-1

Deliver the `portable-pack` skill that copies the manifest set into user scope, safely and idempotently.

- **Consumes:** the `--list-portable` manifest.
- **Produces:** `.claude/skills/portable-pack/` (SKILL.md + `scripts/deploy.sh`); deploy modes
  `--dry-run` and `--verify`; a provenance file written under `${CLAUDE_CONFIG_DIR}` recording the
  source commit; the write-scope fence.

Phase 1 checklist all `[x]`.

- `.claude/skills/portable-pack/tests/deploy.bats`: `deploy --config-dir <tmp>` reproduces exactly the manifest set under
  `<tmp>/{skills,scripts}/`; a second run is a byte-identical no-op.
- `.claude/skills/portable-pack/tests/deploy.bats`: `--verify` exits non-zero after a deployed file is mutated, zero when in sync.
- `.claude/skills/portable-pack/tests/deploy.bats`: the write-scope fence refuses a manifest row resolving outside
  `{skills,scripts,workflows}/` (e.g. rejects any attempt to write `settings.json`).
- **Smoke test:** after `deploy --config-dir <tmp>`, a deployed portable skill's deterministic
  path (e.g. `skill-signals.sh`) runs green with `CLAUDE_CONFIG_DIR=<tmp>` — proving end-to-end
  user-scope portability, not just file copies.

> These bats cases must fail (RED) before `deploy.sh` exists and pass (GREEN) after.

1. Write the failing bats fixtures/cases first (RED); commit them.
2. Implement `deploy.sh`: read the manifest, copy each artifact to its target (bundled scripts
   inside their skill dir; shared scripts to `scripts/`), preserve mode/executable bits, be
   idempotent, and enforce the write-scope fence.
3. Add `--dry-run` (print the plan, write nothing) and `--verify` (diff deployed vs source, report drift).
4. Write the provenance stamp (source commit + timestamp passed in, not read from a forbidden
   clock) under `${CLAUDE_CONFIG_DIR}`.
5. Author `portable-pack/SKILL.md` (WHEN-only description; own resources via `${CLAUDE_SKILL_DIR}`
   / `BASH_SOURCE` per the enforcement rules — it must pass its own gate).

- [x] `deploy` reproduces the manifest set; re-run is a byte-identical no-op (Judge)
- [x] `--dry-run` writes nothing; `--verify` detects drift (Judge)
- [x] Write-scope fence rejects out-of-scope targets (Judge)
- [x] Smoke test green: a deployed skill's deterministic path runs under `CLAUDE_CONFIG_DIR=<tmp>`
- [x] Provenance stamp written; `portable-pack` passes `/skill-review` (incl. `portability`)
- [x] `shellcheck`/`shfmt` clean; `/script-review` on `deploy.sh`; `/markdown-review` on SKILL.md

---

## Phase `phase-3` — [x]

> **Depends on:** phase-2

Deploy portable workflows to user scope iff the enforcement plan proved they load there.

- **Consumes:** the recorded Phase 5 loadability result from the enforcement plan's design doc;
  the deploy mechanism.
- **Produces:** workflow rows honored by `deploy.sh` (target `~/.claude/workflows/`) when loadable;
  otherwise extended `.claude/skills/portable-pack/tests/deploy.bats` asserting no `workflows/` target is written and a recorded
  contingency (in `docs/specs/2026-08-10-portable-pack-deployment-design.md`) that deploys only
  `skill-review`'s deterministic tier.

Phase 2 checklist all `[x]`.

- If loadable: after `deploy --config-dir <tmp>`, the deployed workflow is discovered/runnable
  under `CLAUDE_CONFIG_DIR=<tmp>` (smoke check).
- If not loadable: `.claude/skills/portable-pack/tests/deploy.bats` asserts no `workflows/` target is written and the
  deterministic tier is still deployed; the contingency is recorded in the design doc.

1. Read the enforcement plan's recorded loadability result; select the branch.
2. If loadable: include workflow rows in the manifest→target mapping; smoke-test discovery under a
   temp `CLAUDE_CONFIG_DIR`.
3. If not loadable: write the failing bats assertions in `.claude/skills/portable-pack/tests/deploy.bats` asserting no
   `workflows/` target is written (RED); commit them. Then exclude workflow rows from the
   manifest; document in `docs/specs/2026-08-10-portable-pack-deployment-design.md` that
   `skill-review`'s fan-out stays project-only and its deterministic tier is the user-scope gate
   (prior plan D5).

- [x] Branch selected from the recorded spike result; recorded in this plan's design doc
- [x] Loadable → workflows deployed + smoke-discovered; not loadable → excluded, deterministic tier deployed
- [x] Not-loadable branch: `.claude/skills/portable-pack/tests/deploy.bats` RED cases committed before exclusion; GREEN after
- [x] `node --check` passes on any `.js` touched (via `.claude/scripts/js-syntax-gate.sh`)
- [x] `shellcheck` + `shfmt` clean on changed `deploy.sh`; `/script-review` on `deploy.sh`
- [x] `bats` green; `/workflow-review` clean if any workflow file changed
- [x] `/markdown-review` clean on `docs/specs/2026-08-10-portable-pack-deployment-design.md`

---

## Phase `phase-4` — [x]

> **Depends on:** phase-3

Make source↔deployed divergence observable and document the re-run flow.

- **Consumes:** `deploy --verify`, the provenance stamp.
- **Produces:** a documented sync discipline (edit-in-source, re-deploy); `.claude/skills/portable-pack/tests/verify.bats`
  (drift-detection and stale-vs-drifted assertions); extended `deploy.sh` (`--verify` reporting
  stale-vs-drifted distinctly).

Phase 3 checklist all `[x]`.

- `.claude/skills/portable-pack/tests/verify.bats`: after an out-of-band edit to a deployed artifact, `deploy --verify` exits
  non-zero and names the drifted path; a clean deploy exits zero.
- `.claude/skills/portable-pack/tests/verify.bats`: `--verify` reports when the provenance source commit differs from the
  current source (stale deployment).

1. Write the failing bats cases in `.claude/skills/portable-pack/tests/verify.bats` first (RED): one asserting non-zero exit
   after an out-of-band edit to a deployed artifact; one asserting non-zero when the provenance
   source commit differs from current (stale); commit them.
2. Extend `--verify` to reconcile the provenance stamp against the current source commit and
   report stale-vs-drifted distinctly.
3. Document the discipline in `portable-pack/SKILL.md`: source is IKP; re-deploy after source
   changes; `~/.claude` edits are drift, not canonical.
4. Record the CI-`--verify` idea in Open Questions (not built here).

- [x] `.claude/skills/portable-pack/tests/verify.bats` RED cases committed before implementation; GREEN after (Judge)
- [x] `--verify` distinguishes drift (edited target) from staleness (older provenance) (Judge)
- [x] Sync discipline documented in `portable-pack/SKILL.md`
- [x] `bats` green; `shellcheck`/`shfmt` clean; `/script-review` on changed scripts
- [x] `/markdown-review` clean on changed `portable-pack/SKILL.md`
- [x] `/skill-review` clean on `portable-pack`

---

## Phase `phase-5` — [x]

> **Depends on:** phase-4

Finalize documentation, keep CLAUDE.md a map, and record the CHANGELOG entries.

Phase 4 checklist all `[x]`.

> Judge: exempt — Exports/Docs/CHANGELOG structural phase (unconditionally exempt per write-plan-checklist).

1. Add a concise pointer to `portable-pack` (deploy/verify) from the project `CLAUDE.md`, map-only.
2. Run `/context-review`; resolve all Must-fix items (CLAUDE.md ≤ map size; descriptions WHEN-only,
   third person, ≤ 500 chars).
3. Remove any stale skill references from CLAUDE.md.
4. Add CHANGELOG entries for all phases (one entry per phase), covering the manifest, the deploy
   mechanism, the workflow branch, and the drift guard.

- [x] CLAUDE.md points to `portable-pack` as a map, not a manual
- [x] `/context-review` run; all Must-fix items resolved
- [x] Stale skill references removed from CLAUDE.md
- [x] `portable-pack/SKILL.md` scaffolded via `/skill-creator` or reviewed against the skill-creator template
- [x] `/skill-review` run on `portable-pack`
- [x] CHANGELOG entries added for all phases (one per phase); overall-progress tables updated
- [x] `/markdown-review` clean on all changed docs
- [x] Vision.md reflects current API (no stale type or namespace names); N/A — no Swift authored in this plan
- [x] Evolution table updated if applicable; N/A — no Swift authored in this plan

---

## Phase `phase-6` — [x]

> **Depends on:** phase-5

Create the plan-final commit on the feature branch. The annotated release tag is computed at land,
not here.

Phase 5 checklist all `[x]`.

> Judge: exempt — commit-and-tag phase has no testable unit.

1. `git status` — confirm the working tree is clean (or only intentional final files).
2. Stage any files not yet committed.
3. Commit with a message naming the plan **label** (date-slug), not an invented version:

   ```text
   Plan 2026-08-10-portable-pack-deployment · Phase 6 — Commit & Tag

   Added the portable-pack deploy mechanism: --list-portable manifest, idempotent
   deploy/--dry-run/--verify into ${CLAUDE_CONFIG_DIR}, provenance + drift guard, and
   spike-contingent workflow deployment. Release kind: patch (concrete version assigned at land).
   ```

4. Do **not** run `git tag -a` for the release on the feature branch; the land path stamps the
   version on the master merge commit and fills `> **Landed:** X.Y.Z`.

- [x] Working tree clean after final commit
- [x] Commit message names plan label and release kind
- [x] No release annotated tag created on this branch
- [x] Header still has `> **Release:** patch` and `> **Landed:** _assigned at land_`
