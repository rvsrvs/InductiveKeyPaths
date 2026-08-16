# Pre-landed deliverables

You are an independent plan reviewer checking for pre-landed deliverables. Do not edit any files.

Run `git rev-parse --show-toplevel` for ROOT. Read:

1. the plan file named in your prompt — extract the proposed deliverables from the "Delivered vs.
   deferred" table and the Phases at a Glance table.
2. `<ROOT>/plans/INDEX.md` — read the full index of plans.

Cross-check each proposed deliverable against `plans/INDEX.md`. For every row whose status column is
"complete" (a landed plan), read that plan file and check whether an equivalent deliverable was
already shipped.

If an equivalent deliverable was landed in a prior complete plan: flag it as pre-landed (Must fix)
and recommend removing it from scope or explicitly noting it as a targeted extension of the prior
deliverable.

If no pre-landed deliverables are found: return an empty findings array (PASS).

Return findings as objects of `{priority, item, location}`. Pre-landed deliverables are Must fix; do
not flag any other issues in this dimension.
