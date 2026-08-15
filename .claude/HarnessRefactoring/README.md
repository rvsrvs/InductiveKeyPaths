# Harness Refactoring — the map

**Subject:** reorganising `.claude/` + `.grok/` in InductiveKeyPath into reusable, versioned packs
**Status:** design agreed, corrected after adversarial review, **not started**
**Last updated:** 2026-08-15 (rev 3 — split from two monolithic files into this package)

This is a **map, not a manual.** Nothing below is the content; everything below tells you which
file holds it and why you would open that one. Every page is small enough to read whole, and every
page links back here.

**Ground rule carried from `~/.claude/CLAUDE.md`:** where this document conflicts with a skill's
prose, verify against the live toolchain and trust what the tool actually does.

---

## Start here, depending on what you want

| If you want to… | Open |
|---|---|
| **Resume work in a new session** | this page, then [the sequence](05-migration-sequence.md) — it names the next action |
| **Do the next thing** | [step 0 — the pilot](05-migration-sequence.md) · [F2](findings/02-divergent-hand-ports.md) is why · [§7.5](06-reference-schemas.md#75-worked-example--a-workflow-spec) is the target shape |
| **Understand why this refactor exists** | [F2](findings/02-divergent-hand-ports.md), [F9](findings/09-not-a-dag.md), [F10](findings/10-plugin-root-insufficient.md) — in that order |
| **Know what was already decided** | [decision matrix](04-decisions.md); provenance in [audit §5](audit/05-interview-resolutions.md) |
| **Check a number** | [current state](01-current-state.md) has the counts and the commands; [audit §1](audit/01-verified-claims.md) says which were verified |
| **Find a file on disk** | [source locations](00-sources.md) |
| **Copy a schema** | [reference schemas](06-reference-schemas.md) |
| **Know what a word means here** | [terminology](07-terminology-and-runtimes.md) |
| **Know what is still unresolved** | [decisions §5.2](04-decisions.md#52-open) — exactly two items |

## The whole package

```text
HarnessRefactoring/
  README.md ...................... you are here — the map
  00-sources.md .................. where every artifact lives on disk
  01-current-state.md ............ the counts, and the commands that re-derive them
  findings/ ...................... what the tree actually looks like (F1–F11)
  recommendations/ ............... the design (A–I)
  04-decisions.md ................ settled vs open
  05-migration-sequence.md ....... 15 ordered steps
  06-reference-schemas.md ........ verified marketplace / plugin / hooks / spec shapes
  07-terminology-and-runtimes.md . vocabulary + the runtime/client distinction
  audit/ ......................... the adversarial review that corrected all of the above
```

### [Findings](findings/README.md) — 11 files, one per finding

The three that matter: [F9 — the packs are not a DAG](findings/09-not-a-dag.md) ·
[F10 — `${CLAUDE_PLUGIN_ROOT}` doesn't reach across packs](findings/10-plugin-root-insufficient.md) ·
[F2 — the hand-ports diverged and the gate can't see it](findings/02-divergent-hand-ports.md).
The first two are blockers; the third is the live defect the design exists to close.
The [index](findings/README.md) has a one-line summary of all eleven.

### [Recommendations](recommendations/README.md) — 9 files, A through I

Two independent tracks. **A / H / I** are the workflow-spec track and need no repo surgery.
**B / C / D / E / F / G** are the packaging track, all blocked on
[Rec E — `harness exec`](recommendations/E-harness-cli.md).
The [index](recommendations/README.md) states each claim in one line.

### [Audit](audit/README.md) — 6 files

Not superseded background: it is the evidence layer. Every count in the design links back to it, and
its four design holes (H1–H4) are the reason the sequence looks the way it does. Corrections are
already applied to the design — read the audit for *how it was checked*, not for what to do.

## The argument in six sentences

1. `.claude/` and `.grok/` are one multi-runtime system, and the Rhai half has silently diverged
   because the parity gate compares names, not behaviour ([F1](findings/01-multi-runtime.md),
   [F2](findings/02-divergent-hand-ports.md)).
2. The fix is to put nothing in the workflow layer but orchestration, author one spec, and generate
   every dialect ([Rec A](recommendations/A-workflows-orchestrate.md)).
3. Separately, 71 skills want to become 7 versioned packs
   ([Rec B](recommendations/B-pack-repos.md)) — but they are not yet a DAG, and `core` calls out to
   two packs above it ([F9](findings/09-not-a-dag.md)).
4. No plugin variable can express a cross-pack reference, and 44 skills need one, so `core` must
   install a `harness` shim before anything can be extracted
   ([F10](findings/10-plugin-root-insufficient.md), [Rec E](recommendations/E-harness-cli.md)).
5. The sequence therefore starts with a one-day pilot that changes no structure and closes a real
   defect, then three prerequisite steps, then extraction
   ([sequence](05-migration-sequence.md)).
6. Every premise is settled; two specification details remain
   ([decisions §5.2](04-decisions.md#52-open)).

---

## Provenance — where the old files went

Nothing was dropped. The two originals map onto this package as follows.

**`HARNESS-REFACTOR-PLAN.md`** (1,087 lines):

| Old § | Now |
|---|---|
| §0 How to use | this page |
| §1 Source locations | [00-sources.md](00-sources.md) |
| §2 Current state + commands | [01-current-state.md](01-current-state.md) |
| §3.1 – §3.11 Findings | [findings/01](findings/01-multi-runtime.md) … [findings/11](findings/11-executable-index.md) |
| §4.1 – §4.9 Recommendations A–I | [recommendations/A](recommendations/A-workflows-orchestrate.md) … [I](recommendations/I-authoring-tooling.md) |
| §5 Decision matrix | [04-decisions.md](04-decisions.md) |
| §6 Migration sequence | [05-migration-sequence.md](05-migration-sequence.md) |
| §7.1 – §7.5 Schemas | [06-reference-schemas.md](06-reference-schemas.md) |
| §8 Terminology + runtime topology | [07-terminology-and-runtimes.md](07-terminology-and-runtimes.md) |

**`REVIEW-FINDINGS.md`** (271 lines):

| Old § | Now |
|---|---|
| Header / method / outcome | [audit/README.md](audit/README.md) |
| §1 Claims verified correct | [audit/01](audit/01-verified-claims.md) |
| §2 Design holes H1–H4 | [audit/02](audit/02-design-holes.md) |
| §3 Corrected facts C1–C6 | [audit/03](audit/03-corrected-facts.md) |
| §4 Gaps closed | [audit/04](audit/04-gaps-closed.md) |
| §5 Interview resolutions | [audit/05](audit/05-interview-resolutions.md) |
| §6 Still open | [audit/06](audit/06-still-open.md) |

Section numbers from the old files are preserved as citations at the top of every page, so a
reference to "plan §3.9" or "H2" still resolves.
