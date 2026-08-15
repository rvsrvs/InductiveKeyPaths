# F3 — The portability classifier measures the wrong axis

*Plan §3.3.* Up: [Findings index](README.md) · [Map](../README.md)

`check-portability.sh` emits `SCOPE=portable|project`, but all 42 `project` verdicts across the 71
skills came from one finding: `OWN_RESOURCE_TOPLEVEL_REF` — a **path-hygiene** defect, not domain
coupling. It classifies `inductive-keypath` (the most project-bound skill in the tree) as *portable*,
and `xcode-build-expert` (maximally reusable) as *project*.

**Fix:** keep the script, rename its output to `RELOCATABLE=yes|no`, and declare domain scope
separately. Relocatability is derived; scope is declared.

**Second defect, worse:** the finding name is accurate — it detects *own-resource* refs only. It is
blind to the cross-skill and cross-pack refs that [§3.9](09-not-a-dag.md) shows are the actual
extraction blocker. Any plan that treats "classifier clean" as "safe to extract" is reading a green
light off the wrong instrument. `check-portability.sh` must also gain a `CROSS_PACK_REF` finding —
and, since `harness doctor` consumes it, the script itself must move from `skills/skill-review/scripts/`
into `core/scripts/` (see [§3.9](09-not-a-dag.md)).

---

**Leads to:** [Rec C — frontmatter axes](../recommendations/C-frontmatter-axes.md) (`RELOCATABLE` is the derived axis) ·
[Rec E — `harness doctor`](../recommendations/E-harness-cli.md) ·
[Sequence steps 1–2](../05-migration-sequence.md)
**Audit:** [C2 — the example was half wrong](../audit/03-corrected-facts.md#c2--33s-example-was-half-wrong) ·
[verified — 42 project / 29 portable](../audit/01-verified-claims.md)
