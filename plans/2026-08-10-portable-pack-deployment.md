# Portable Pack Deployment to User Scope

> **Release:** patch
> **Landed:** _assigned at land_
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
caught rather than silent. The enforcement plan's D5 spike resolved that workflows do not load at
user scope; `deploy.sh` therefore deploys only skills and shared scripts (deterministic tier).

| Concern | Prior plan (enforcement) end state | This plan end state |
|---|---|---|
| Identify movable set | `check-portability.sh` classifies one target; `portable:` / `# portability:` declared + closure-checked | `check-portability.sh --list-portable` emits the whole portable-closure set as a machine-readable manifest |
| Move skills | resolution correct in place; nothing copied to user scope | `portable-pack deploy` copies portable skills (bundled scripts included) into `~/.claude/skills/` |
| Move shared scripts | consumers resolve via `${CLAUDE_CONFIG_DIR}`; script not present there | portable shared scripts deployed to `~/.claude/scripts/`; closure resolves at user scope |
| Move workflows | contingent on the enforcement plan's Phase 5 spike | D5 resolved: do not load at user scope; deterministic tier only; no workflow rows in deploy |
| Drift / provenance | n/a | provenance stamp in `~/.claude`; `deploy --verify` flags any divergence from source |
| Deferred | — | bidirectional sync (edits in `~/.claude` flowing back); scheduled/auto deploy; making `~/.claude` the canonical source |

Explicit regression contract — these must remain true after this plan:

- The InductiveKeyPath repo's own project-scoped skills, workflows, and scripts keep working
  in-repo, unchanged; the source tree is read, never rewritten, by deployment.
- The enforcement tooling (classifier, `portability` rule family, signals) is consumed, not
  modified.
- `~/.claude`'s already-tracked artifacts (`project-*`, `skill-creator`) keep working; a deploy
  overwrites them with byte-identical source (idempotent), never a divergent copy.
- Point-Free `pfw-*` symlinks and every ephemeral/secret path in `~/.claude` (`settings.json`,
  `projects/`, caches) are never touched — deploy writes only manifest artifacts.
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
| Enforcement plan not landed → classifier/declarations absent | Med | Phase 0 hard-gates on the prior plan's Landed stamp (or `0.4.20` tag) and `check-portability.sh` existing; HALT otherwise |
| Deploy overwrites a user's local `~/.claude` edits | Med | `--dry-run` + `--verify` first; provenance stamp; documented "edit in source, re-deploy" discipline; deploy touches only manifest paths |
| Workflows not loadable at user scope (D5 resolved) | Low | D5 resolved: workflows do not load at user scope; Phase 3 deploys only the deterministic tier — no conditional branch remains |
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
| D5 | Workflows do not deploy — spike resolved "Does not load" | User-scope workflow discovery was the plan-1 open question; answered by the enforcement plan | Always deploy; gate on spike; deterministic tier only | Resolved: workflows do not load at user scope; deterministic tier only; no workflow rows in `deploy.sh` |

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

The enforcement plan's Phase 5 spike recorded the result: workflows **do not load at user scope**.
This plan therefore excludes all workflow rows from `deploy.sh`'s manifest→target mapping. Only
`skill-review`'s deterministic tier is deployed to user scope; the fan-out stays project-only,
exactly as the prior plan's D5 contingency prescribes. This decision is closed — no conditional
branch remains in Phase 3.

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
| Workflows excluded (D5 not-loadable) | 3 | record D5 resolution; exclude workflow rows from `deploy.sh`; document deterministic-tier-only | bats: no `workflows/` target written; contingency recorded in design doc |
| Drift never silent | 4 | `--verify` + provenance reconciliation; documented re-run | bats: verify non-zero on introduced drift |

---

## Phases at a Glance

| Phase | Status |
|---|---|
| phase-0 | [ ] not-started |
| phase-1 | [ ] not-started |
| phase-2 | [ ] not-started |
| phase-3 | [ ] not-started |
| phase-4 | [ ] not-started |
| phase-5 | [ ] not-started |
| phase-6 | [ ] not-started |

---

## Phase `phase-0` — [ ]

> **Depends on:** _none (root)_

Confirm the enforcement prerequisite is met and the starting state is clean.

Fresh session on `wt/claude`; Plan `2026-08-10-portability-enforcement-and-skill-workflow-script-scoping` **landed**.

> Judge: exempt — housekeeping phase has no testable unit beyond the gate itself.

1. Run the branch gate: `bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight --rebase`
2. **Hard prerequisite:** confirm the enforcement plan is landed by running
   `grep 'Landed:.*0\.' plans/2026-08-10-portability-enforcement-and-skill-workflow-script-scoping.md`
   (or `git tag -l '0.4.20'`) and that
   `.claude/skills/skill-review/scripts/check-portability.sh` exists and is executable.
   If either check fails → **HALT**; this plan cannot proceed without it.
   (`--list-portable` is a Phase 1 deliverable; its readiness is checked at Phase 1 start.)
3. Note any open P1/P2 bugs affecting scope; record in the phase commit message.

- [ ] Branch gate green; working tree clean
- [ ] Enforcement plan landed (Landed stamp present or `git tag -l '0.4.20'` non-empty); `check-portability.sh` exists and is executable
- [ ] Open P1/P2 blockers reviewed; none block this plan's scope

---

## Phase `phase-1` — [ ]

> **Depends on:** phase-0

Emit the portable-closure set as a machine-readable manifest and settle the deployment model.

- **Consumes:** `check-portability.sh` (single-target classification) from the enforcement plan.
- **Produces:** a `--list-portable` batch mode on `check-portability.sh` emitting a manifest
  (artifact kind, source path, target user-scope path) for the full portable closure;
  `docs/specs/2026-08-10-portable-pack-deployment-design.md` capturing D1–D5, the manifest format,
  the write-scope fence, and the provenance-stamp format.

Phase 0 checklist all `[x]`. Confirm `check-portability.sh --list-portable` does not yet exist
(or exits non-zero for the flag) — this phase adds it.

- `.claude/skills/skill-review/tests/list-portable.bats`: `--list-portable` over a fixture tree lists exactly the
  `portable`-declared, closure-green artifacts and **excludes** every project-bound one and every
  `pfw-*` entry.
- `.claude/skills/skill-review/tests/list-portable.bats`: each manifest row maps a source path to
  the correct `skills/` \| `scripts/` \| `workflows/` target path.

> These bats cases must fail (RED) before `--list-portable` exists and pass (GREEN) after.

1. Write the failing bats fixtures/cases first (RED); commit them.
2. Implement `--list-portable`: reuse the derivation logic; emit one row per portable artifact
   with kind, source path, and computed target path; refuse to list anything project-bound.
3. Author the design doc: manifest schema, target-path rules (bundled scripts travel with the
   skill; shared scripts → `scripts/`; workflows → `workflows/`), write-scope fence, provenance
   file format.

- [ ] `--list-portable` emits the full portable-closure manifest; excludes project-bound + `pfw-*`
- [ ] Manifest maps each source to its correct user-scope target path
- [ ] `docs/specs/2026-08-10-portable-pack-deployment-design.md` records D1–D5 + formats
- [ ] `.claude/skills/skill-review/tests/list-portable.bats` green (RED before, GREEN after)
- [ ] `shellcheck` + `shfmt` clean on `check-portability.sh`; `/script-review` on `check-portability.sh`
- [ ] `/markdown-review` clean on the design doc

---

## Phase `phase-2` — [ ]

> **Depends on:** phase-1

Deliver the `portable-pack` skill that copies the manifest set into user scope, safely and idempotently.

- **Consumes:** the `--list-portable` manifest.
- **Produces:** `.claude/skills/portable-pack/` (SKILL.md + `scripts/deploy.sh`); deploy modes
  `--dry-run` and `--verify`; a provenance file written under `${CLAUDE_CONFIG_DIR}` recording the
  source commit; the write-scope fence.

Phase 1 checklist all `[x]`.

- `.claude/skills/portable-pack/tests/deploy.bats`: `deploy --config-dir <tmp>` reproduces exactly
  the manifest set under `<tmp>/{skills,scripts}/`; a second run is a byte-identical no-op.
- `.claude/skills/portable-pack/tests/deploy.bats`: `--verify` exits non-zero after a deployed file
  is mutated, zero when in sync.
- `.claude/skills/portable-pack/tests/deploy.bats`: the write-scope fence refuses a manifest row
  resolving outside `{skills,scripts,workflows}/` (e.g. rejects any attempt to write `settings.json`).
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

- [ ] `deploy` reproduces the manifest set; re-run is a byte-identical no-op (Judge)
- [ ] `--dry-run` writes nothing; `--verify` detects drift (Judge)
- [ ] Write-scope fence rejects out-of-scope targets (Judge)
- [ ] Smoke test green: a deployed skill's deterministic path runs under `CLAUDE_CONFIG_DIR=<tmp>`
- [ ] Provenance stamp written; `portable-pack` passes `/skill-review` (incl. `portability`)
- [ ] `shellcheck`/`shfmt` clean; `/script-review` on `deploy.sh`; `/markdown-review` on SKILL.md

---

## Phase `phase-3` — [ ]

> **Depends on:** phase-2

Record the D5 resolution (workflows do not load at user scope) and ensure `deploy.sh` excludes
workflow rows and documents `skill-review`'s deterministic-tier-only constraint. The "If loadable"
branch is a resolved dead path — no workflow deployment is built here.

- **Consumes:** the recorded D5 resolution from the enforcement plan's design doc ("Does not
  load"); the deploy mechanism from Phase 2.
- **Produces:** `deploy.sh` extended to exclude all workflow rows from the manifest→target mapping
  and assert the exclusion; the design doc updated to record the deterministic-tier-only
  contingency (workflows stay project-only, per prior plan D5).

Phase 2 checklist all `[x]`.

- `.claude/skills/portable-pack/tests/deploy.bats`: asserts no `workflows/` target is ever written
  by `deploy.sh` and that the deterministic tier is still deployed; the contingency is recorded in
  the design doc.

1. Confirm the enforcement plan's design doc records D5 as "Does not load"; note the commit or
   section reference in this plan's design doc.
2. Extend `deploy.sh`: add an explicit guard that excludes any workflow-kind manifest rows and logs
   the exclusion; update the design doc with the deterministic-tier-only statement.
3. Document in the design doc that `skill-review`'s fan-out stays project-only and its
   deterministic tier is the user-scope gate (prior plan D5, resolved).

- [ ] D5 resolved not-loadable — recorded in the design doc; no `workflows/` target written by `deploy.sh`
- [ ] Deterministic-tier-only contingency recorded in the design doc
- [ ] `deploy.sh` exclusion guard present; `.claude/skills/portable-pack/tests/deploy.bats` green
- [ ] `shellcheck` + `shfmt` clean on `deploy.sh`; `/script-review` on `deploy.sh`
- [ ] `/markdown-review` clean on the design-doc update
- [ ] D5 resolved not-loadable — no workflow file written; JS gate vacuously satisfied

---

## Phase `phase-4` — [ ]

> **Depends on:** phase-3

Make source↔deployed divergence observable and document the re-run flow.

- **Consumes:** `deploy --verify`, the provenance stamp.
- **Produces:** `deploy.sh` extended with stale-vs-drifted `--verify` reconciliation; a documented
  sync discipline (edit-in-source, re-deploy); a `verify` summary that reconciles the provenance
  stamp against the current source commit.

Phase 3 checklist all `[x]`.

- `.claude/skills/portable-pack/tests/verify.bats`: after an out-of-band edit to a deployed
  artifact, `deploy --verify` exits non-zero and names the drifted path; a clean deploy exits zero.
- `.claude/skills/portable-pack/tests/verify.bats`: `--verify` reports when the provenance source
  commit differs from the current source (stale deployment).

1. Extend `--verify` to reconcile the provenance stamp against the current source commit and
   report stale-vs-drifted distinctly.
2. Document the discipline in `portable-pack/SKILL.md`: source is IKP; re-deploy after source
   changes; `~/.claude` edits are drift, not canonical.
3. Record the CI-`--verify` idea in Open Questions (not built here).

- [ ] `--verify` distinguishes drift (edited target) from staleness (older provenance) (Judge)
- [ ] Sync discipline documented in `portable-pack/SKILL.md`
- [ ] `.claude/skills/portable-pack/tests/verify.bats` green
- [ ] `shellcheck`/`shfmt` clean on `deploy.sh`; `/script-review` on `deploy.sh`
- [ ] `/markdown-review` clean on `portable-pack/SKILL.md`

---

## Phase `phase-5` — [ ]

> **Depends on:** phase-4

Finalize documentation, keep CLAUDE.md a map, and record the CHANGELOG entries.

Phase 4 checklist all `[x]`.

> Judge: exempt — documentation phase.

1. Invoke `/skill-creator` on `portable-pack`; update `CLAUDE.md` if the skill-creator audit
   requires it (description, WHEN-only form, resource-resolution compliance).
2. Add a concise pointer to `portable-pack` (deploy/verify) from the project `CLAUDE.md`, map-only.
3. Run `/context-review`; resolve all Must-fix items (CLAUDE.md ≤ map size; descriptions WHEN-only,
   third person, ≤ 500 chars).
4. Remove any stale skill references from CLAUDE.md.
5. Add CHANGELOG entries for all phases (one entry per phase), covering the manifest, the deploy
   mechanism, the D5 resolution, and the drift guard.

- [ ] `/skill-creator` invoked on `portable-pack`; CLAUDE.md updated if needed
- [ ] CLAUDE.md points to `portable-pack` as a map, not a manual
- [ ] `/context-review` run; all Must-fix items resolved
- [ ] Stale skill references removed from CLAUDE.md
- [ ] `/skill-review` run on `portable-pack`
- [ ] CHANGELOG entries added for all phases (one per phase); overall-progress tables updated
- [ ] `/markdown-review` clean on all changed docs
- [ ] Vision.md: N/A — this plan introduces no new Swift API; no Vision.md update needed

---

## Phase `phase-6` — [ ]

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

- [ ] Working tree clean after final commit
- [ ] Commit message names plan label and release kind
- [ ] No release annotated tag created on this branch
- [ ] Header still has `> **Release:** patch` and `> **Landed:** _assigned at land_`
