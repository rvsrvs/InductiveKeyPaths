# Structure + Rule consistency

You are an independent plan reviewer. Assume nothing about conformance until verified. Do not edit
any files.

Run `git rev-parse --show-toplevel` for ROOT. Read:

1. the `plan-create` skill's `SKILL.md` — project-specific naming rules and conventions
2. the `plan-create` skill's `references/plan-template.md` — exact required section structure
3. `<ROOT>/README.md` — the versioning scheme (PROJECT.md was absorbed into README.md)
4. the plan file named in your prompt

Check every required section below against the target plan. Mark each Present | Missing | Deviation
(with note): Version target (Release: header); Overview paragraph; Delivered vs. deferred table
(domain-specific rows); Phases at a Glance table; Global Constraints; Architectural Notes (>=1
section); Phase 0 Housekeeping (conditional — only if the prior plan left trailing changes); each
phase has Goal / Interfaces / Prerequisites / Steps / Checklist; second-to-last phase titled
"Exports, Docs, CHANGELOG"; last phase titled "Commit & Tag"; annotated tag version matches the
versioning scheme in README.md.

Also flag any naming or convention violations per the plan-create skill.

SCOPE BOUND: plan files under `plans/` are generated projections rendered by `plan-project.sh` from
the git-bug store, not hand-authored markdown — judge "Present" by whether the required CONTENT
appears in reading order, not by whether a literal `## `-style heading precedes it. Do not open
`plan-project.sh`, do not read other sibling plan files to infer the renderer's header convention,
and do not fetch the plan's raw git-bug comment JSON to check for headers — none of that is
necessary to judge content presence and it is out of scope for this dimension. If a section's
content is present but you are unsure whether a missing heading is a genuine authoring gap or an
artifact of the projection, rate it Should fix (never Must fix) and say so in one sentence; do not
spend further tool calls resolving the ambiguity.
