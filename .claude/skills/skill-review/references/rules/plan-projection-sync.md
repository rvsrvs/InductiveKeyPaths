# Plan-projection sync

**Origin:** bug `0e2d247` fix #5, filed during the plan-projection-race investigation.
`plan-project.sh` is the sole place that overwrites a projected `plans/<slug>.md` or
`plans/INDEX.md`; it now carries a staleness guard (`plan-projection-guard.sh`) that refuses
to clobber a file touched since its own last write. This rule is the authoring-time
counterpart: it flags a skill or workflow whose *documented* process would trip that guard (or
silently lose an edit on a run predating it) — not only the runtime defect.

## Signals

| Signal | Meaning |
|---|---|
| `PLAN_PROJECTION_DIRECT_WRITE_HITS` | Lines directing a direct write/edit of `plans/*.md` or `plans/INDEX.md` — `Edit`/`Write`/`MultiEdit` tool language, "hand-edit", or a raw shell redirect into the path — rather than delegating the write to `plan-project.sh` / `plan-index.sh`. |
| `PLAN_PROJECTION_REGEN_HITS` | Calls to the projection regenerator: `plan-project.sh`, or `plan-index.sh` in whole-store index mode. |
| `PLAN_PROJECTION_SYNC_HITS` | Calls to the git-bug sync path: `plan-reimport.sh` / `plan-import.sh`. |

These are raw line counts from a single grep pass — they seed candidates, they do not replace
reading the skill. Confirm each candidate against the surrounding text before flagging it.

## Rule

**Must fix** when all three hold:

1. `PLAN_PROJECTION_DIRECT_WRITE_HITS > 0` — the skill directs a direct write to a projected file.
2. `PLAN_PROJECTION_REGEN_HITS > 0` — the skill (or a skill it chains into, e.g. `phase-ledger`,
   `plan-project.sh index`) also regenerates the same projected file from git-bug.
3. `PLAN_PROJECTION_SYNC_HITS == 0` — nothing pushes the direct edit into git-bug
   (`plan-reimport.sh` / `plan-import.sh`) between steps 1 and 2.

Read the ordering, not just the presence: a sync call that comes *after* the regen call does
not close the gap — the regen already ran against a stale git-bug state.

## Escape valves (do not flag)

- **Mutually exclusive `SOURCE` branches.** A skill may correctly branch on `SOURCE=file` vs.
  `SOURCE=gitbug` (`plan-resolve.sh`) and hand-edit `plans/<file>` only in the file-fallback
  branch, while a *different* branch handles the git-bug-backed regen. The two are gated by
  disjoint conditions on the same run, not a same-run race — this is the `phase-implement`
  Step 11 pattern. Flag only when the direct write and the regen call are reachable in the
  same run without an intervening branch that makes them mutually exclusive.
- **Delegation to a guarded script.** A skill that calls `plan-index.sh add` / `complete` /
  `repair` / `merge-resolve` (additive or conflict-resolving file surgery, not a whole-file
  regen) is not the anti-pattern even though it touches `plans/INDEX.md` — the write happens
  inside the script, under the script's own guard, not via a direct `Edit`/`Write` tool call
  documented in the skill body.
- **Negated instructions.** A line reading "do not hand-edit the projected file" is the skill
  correctly *forbidding* the anti-pattern, not committing it — `PLAN_PROJECTION_DIRECT_WRITE_HITS`
  already excludes lines matching a negation cue (`do not`, `never`, `must not`, `refus*`,
  `forbid*`) on the same line, but re-check phrasing the regex may have missed.

## Should fix

A skill that calls `plan-project.sh` or `plan-index.sh` (regen) at all, on a target repo that
also has `plans/` and the plan-tracking scripts, but never mentions `plan-reimport.sh` /
`plan-import.sh` anywhere in the skill family it participates in (check sibling skills it
chains into, not just the SKILL.md under review) — worth a note even without a same-run direct write, since the
next author to extend the skill has no signpost that a sync step exists.

## Applicability

This rule is InductiveKeyPath-specific: it names `plans/`, `plan-project.sh`, `plan-index.sh`,
`plan-reimport.sh`, and `plan-import.sh` — tooling that exists only in projects using this
repo's git-bug-backed plan tracking. On a target repo without those scripts, all three signals
are structurally zero (the skill under review cannot reference scripts that do not exist in its
own repo) and the rule is a silent no-op — it does not need a separate portability guard.
