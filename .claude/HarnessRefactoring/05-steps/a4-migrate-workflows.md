# A4 · Migrate the other twelve workflows; retire the parity gate

*Track A, step 4. New.* Up: [Steps](README.md) · [Map](../README.md)

**Precondition** — [A3](a3-emitters.md): both emitters round-trip one workflow against goldens.

**Action**

1. For each of the remaining 12 workflows, author the `.workflow.yaml` and regenerate both dialects.
   Take them in ascending order of divergence, so the cheap ones build confidence:
   `issue-compliance-check` (done in A1) → `wiki-audit` → … → `plan-implement` (400 JS lines vs 68
   Rhai) and `issue-triage` (520 vs 170) last.
2. Stamp every generated file with a provenance header naming its spec and the emitter version.
3. Delete the hand-written `.js` and `.rhai`. They are now build output.
4. **Decide the parity gate's fate and act on it.**
   [F2](../02-findings/02-divergent-hand-ports.md) is that the gate is blind — it compares only
   `name`, `description` and phase titles. Once both dialects come from one spec, name-parity is
   vacuous. Repoint `check-workflow-parity.sh` to **regenerate-and-diff**: emit from the spec, diff
   against the committed output, fail on any difference. That is a real gate, and it is the same
   script's call sites.
   [Rec E](../03-recommendations/E-harness-cli.md) lists the gate as a permanent `cc-harness doctor`
   input — this is the step that makes that listing true rather than vestigial.

Order, from the census's per-file rows (regex / member-op counts today): `session-refine` 0/0 ·
`workflow-create` 0/1 · `session-audit` 1/1 · `issue-fix-sweep` 0/2 · `wiki-audit` 0/3 ·
`plan-review-complete` 0/5 · `stop-review-sweep` 0/6 · `skill-review` 0/7 · `plan-review` 0/13 ·
`issue-fix` 7/14 · `plan-implement` 1/15 · `issue-triage` 8/69. Everything not yet evicted from a
workflow when you port it becomes a `script` step in its spec (that *is* [A5](a5-evict-remaining.md)
happening early), so the two orders are the same order.

While the workflows still live in this repo the generated `.js` and `.rhai` are **committed** at
`.claude/workflows/` and `.grok/workflows/` — Claude Code and Grok Build read those paths, and nothing
else delivers them until a pack does ([B9](b9-extract-knowledge.md)+). Add both paths to
`check-scripting-language-policy.sh`'s `PRUNE_PREFIXES` in this step
([§10.3](../10-language-policy.md#103-the-rule-is-already-enforced--and-it-already-knows-about-authored)):
they are build output now.

**Done when**

```bash
cd "$REPO"
ls .claude/workflows/*.workflow.yaml | wc -l            # 13
grep -L 'GENERATED FROM' .claude/workflows/*.js         # empty — every dialect is stamped
grep -L 'GENERATED FROM' .grok/workflows/*.rhai         # empty
bash .claude/scripts/check-workflow-parity.sh           # now regenerate-and-diff, exits 0
git status --porcelain .claude/workflows .grok/workflows # clean after a full regen
```

**Back out by** — the hand-written dialects are one `git revert` away, per workflow. Migrate and
commit **one workflow at a time** so a bad port is a one-file revert, not a twelve-file one.

**Size** — 1–2 weeks. Twelve ports, and the two big ones are genuinely hard.

---

**Reads:** [F2](../02-findings/02-divergent-hand-ports.md) ·
[Rec J](../03-recommendations/J-emitter-implementation.md)
