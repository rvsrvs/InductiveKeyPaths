# Harness Refactoring — the map

**Subject:** reorganising `.claude/` + `.grok/` in InductiveKeyPath into reusable, versioned packs
**Status:** design agreed, **not started**
**Last updated:** 2026-08-15 (rev 8 — third adversarial review, toolchain re-probed) — revision
history in [audit §8](audit/08-revision-log.md#rev-8--the-third-review-toolchain-re-probed-plan-made-implementable-end-to-end)

This is a **map, not a manual.** Nothing below is the content; everything below tells you which
file holds it and why you would open that one. Every page is small enough to read whole, and every
page links back here.

**Ground rule carried from `~/.claude/CLAUDE.md`:** where this document conflicts with a skill's
prose, verify against the live toolchain and trust what the tool actually does. Applying that rule to
this document is what produced [§8](08-native-mechanisms.md) and
[§9.1](09-target-state.md#91-one-pack-both-hosts).

**These pages state what is true.** Where an earlier draft said something different, the record is in
[audit §8 — the revision log](audit/08-revision-log.md), not in the design page. A reader here should
find the system described, not an argument with a previous version of it.

---

## Start here, depending on what you want

| If you want to… | Open |
|---|---|
| **Resume work in a new session** | this page, then [the steps index](05-steps/README.md) — it names the next action |
| **Run the whole thing unattended** | [autonomous run](05-steps/autonomous-run.md) — one linear order, the defaults, the escalation protocol, the setup you do once, and [the driver](05-steps/driver/README.md) |
| **Do the next thing** | [A0 — freeze the grammar](05-steps/a0-freeze-grammar.md), then [A1 — the pilot](05-steps/a1-pilot-eviction.md) · [F2](02-findings/02-divergent-hand-ports.md) is why |
| **Start the packaging track instead** | [B0 — build `cc-harness exec`](05-steps/b0-harness-exec.md). Nothing else in track B is safe first |
| **Understand why this refactor exists** | [F2](02-findings/02-divergent-hand-ports.md), [F9](02-findings/09-not-a-dag.md), [F10](02-findings/10-plugin-root-insufficient.md) — in that order |
| **Know what the harness already does for you** | [§8 — native mechanisms](08-native-mechanisms.md). Read this before building anything |
| **Know which language to write something in** | [§10 — language policy](10-language-policy.md). Markdown, Swift, bash 5 authored; interop dialects generated |
| **See where everything ends up** | [§9 — target state](09-target-state.md). Both repo trees, every scope on your machine, every component annotated exists/moves/must-be-written |
| **Know what was already decided** | [decision matrix](04-decisions.md); provenance in [audit §5](audit/05-interview-resolutions.md) |
| **Check a number** | [current state](01-current-state.md) has the counts and the commands; [audit §1](audit/01-verified-claims.md) records how each was verified |
| **Know what changed, and why** | [audit §8 — the revision log](audit/08-revision-log.md) |
| **Find a file on disk** | [source locations](00-sources.md) |
| **Copy a schema** | [reference schemas](06-reference-schemas.md) |
| **Know what a word means here** | [terminology](07-terminology-and-runtimes.md) |
| **Know what is still unresolved** | [decisions §5.2](04-decisions.md#52-open) |
| **Know what the third review changed, before you start** | [audit §8, rev 8](audit/08-revision-log.md#rev-8--the-third-review-toolchain-re-probed-plan-made-implementable-end-to-end) — five toolchain facts and every stale number |

## The whole package

```text
HarnessRefactoring/
  README.md ...................... you are here — the map
  00-sources.md .................. where every artifact lives on disk
  01-current-state.md ............ the counts, and the commands that re-derive them
  02-findings/ ................... what the tree actually looks like (F1–F11)
  03-recommendations/ ............ the design (A–J)
  04-decisions.md ................ settled vs open, with how each was verified
  05-steps/ ...................... two tracks, one page per step; autonomous-run.md + driver/ run them unattended
  06-reference-schemas.md ........ verified marketplace / plugin / hooks / spec shapes
  07-terminology-and-runtimes.md . vocabulary + the runtime/client distinction
  08-native-mechanisms.md ........ what Claude Code supplies vs what `harness` must
  09-target-state.md ............. the destination: both repos, every scope, every component
  10-language-policy.md .......... md / Swift / bash 5 authored; js / rhai emitted
  audit/ ......................... the two adversarial reviews that corrected all of the above
```

**On the numbering:** flat files are numbered *old plan § minus 1*, and `02`/`03` are the two
directories — `02-findings/` is old §3, `03-recommendations/` is old §4. Nothing is skipped.

### [Findings](02-findings/README.md) — 11 files, one per finding

The three that matter: [F9 — the packs are not a DAG](02-findings/09-not-a-dag.md) ·
[F10 — `${CLAUDE_PLUGIN_ROOT}` doesn't reach across packs](02-findings/10-plugin-root-insufficient.md) ·
[F2 — the hand-ports diverged and the gate can't see it](02-findings/02-divergent-hand-ports.md).
The first two are blockers; the third is the live defect the design exists to close.
The [index](02-findings/README.md) has a one-line summary of all eleven.

### [Recommendations](03-recommendations/README.md) — 10 files, A through J

Two independent tracks. **A / H / I / J** are the workflow-spec track and need no repo surgery.
**B / C / D / E / F / G** are the packaging track, all blocked on
[Rec E — `cc-harness exec`](03-recommendations/E-harness-cli.md).
The [index](03-recommendations/README.md) states each claim in one line.

### [Steps](05-steps/README.md) — 21 pages, two tracks

Every page carries **precondition · action · done when · back out by · size**, and "done when" is
always a command that exits 0. Track A (A0–A5) is the behaviour change; track B (B0–B14) is
structure. They share exactly one join.

### [Audit](audit/README.md) — 8 files

Not superseded background: it is the evidence layer, and the only place that records what earlier
drafts said. [§2](audit/02-design-holes.md)'s four design holes are why the steps look the way they
do; [§7](audit/07-second-review.md) is the second adversarial review;
[§8](audit/08-revision-log.md) is the running log of every correction since. Read the audit for *how
it was checked*, not for what to do.

## The argument in seven sentences

1. `.claude/` and `.grok/` are one multi-runtime system, and the Rhai half has silently diverged
   because the parity gate compares names, not behaviour ([F1](02-findings/01-multi-runtime.md),
   [F2](02-findings/02-divergent-hand-ports.md)). Both hosts read the *same* packs — Claude Code even
   loads workflows from them — so only Grok's workflows need syncing
   ([§9.1](09-target-state.md#91-one-pack-both-hosts)).
2. The fix is to put nothing in the workflow layer but orchestration, author one spec, and generate
   every dialect ([Rec A](03-recommendations/A-workflows-orchestrate.md)) — which means building the
   emitters ([Rec J](03-recommendations/J-emitter-implementation.md)) in
   [A3](05-steps/a3-emitters.md).
3. Separately, 71 skills want to become 7 versioned packs (plus 20 forked third-party skills in an
   eighth, `vendor`) ([Rec B](03-recommendations/B-pack-repos.md)) — but they are not yet a DAG, and
   `core` calls out to two packs above it ([F9](02-findings/09-not-a-dag.md)).
4. No plugin variable can express a cross-pack reference, and ~26 call sites need one, so `core` must
   ship a `harness` shim before anything can be extracted
   ([F10](02-findings/10-plugin-root-insufficient.md), [Rec E](03-recommendations/E-harness-cli.md)).
5. That shim needs **two** resolution modes — working tree and installed pack set — or the weeks
   between rewriting the call sites and extracting `core` leave the tree unusable
   ([B0](05-steps/b0-harness-exec.md)).
6. So the work splits: a spec track that delivers behaviour from day one, and a packaging track that
   delivers nothing observable until it finishes ([steps](05-steps/README.md)).
7. Every design decision is settled; what remains is one probe ([B5](05-steps/b5-prove-the-loop.md)
   watches `dependencies` install transitively) and one deliberate per-pack deferral
   ([decisions §5.2](04-decisions.md#52-open)).

---

## Provenance — where the old files went

Nothing was dropped. Both originals are still on disk at `.claude/HARNESS-REFACTOR-PLAN.md` and
`.claude/REVIEW-FINDINGS.md`, so this is checkable by diff rather than by trust.

**`HARNESS-REFACTOR-PLAN.md`** (1,087 lines):

| Old § | Now |
|---|---|
| §0 How to use | this page |
| §1 Source locations | [00-sources.md](00-sources.md) |
| §2 Current state + commands | [01-current-state.md](01-current-state.md) |
| §3.1 – §3.11 Findings | [02-findings/01](02-findings/01-multi-runtime.md) … [02-findings/11](02-findings/11-executable-index.md) |
| §4.1 – §4.9 Recommendations A–I | [03-recommendations/A](03-recommendations/A-workflows-orchestrate.md) … [I](03-recommendations/I-authoring-tooling.md) |
| §5 Decision matrix | [04-decisions.md](04-decisions.md) |
| §6 Migration sequence | [05-steps/](05-steps/README.md) — 15 steps became 21, in two tracks; the [provenance table](05-steps/README.md#provenance--the-old-fifteen) maps each one |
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

**Pages with no §-number ancestor** — added after the originals, and listed in
[audit §8](audit/08-revision-log.md) with the evidence that prompted each:
[05-steps/](05-steps/README.md) · [08-native-mechanisms.md](08-native-mechanisms.md) ·
[09-target-state.md](09-target-state.md) · [10-language-policy.md](10-language-policy.md) ·
[Rec J](03-recommendations/J-emitter-implementation.md) ·
[audit/07](audit/07-second-review.md) · [audit/08](audit/08-revision-log.md).

Section numbers from the old files are preserved as citations at the top of every page, so a
reference to "plan §3.9", "H2" or "SR-B3" still resolves.
