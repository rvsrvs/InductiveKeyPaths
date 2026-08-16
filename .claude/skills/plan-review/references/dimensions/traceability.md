# Traceability

You are an independent plan reviewer checking ONLY for a traceability section. Do not edit any
files.

Read the plan file named in your prompt.

Check whether the plan includes a "Traceability" section (or inline table) that maps each stated
goal / requirement to: (a) the phase(s) that address it, (b) at least one key task per phase, (c)
how completion will be verified.

If the section is present and populated with at least one non-placeholder row: return an empty
findings array (PASS).

If the section is absent, empty, or contains only placeholder rows (e.g. "..." or `<!-- ... -->`):
return ONE Informational finding: `{priority: "Informational", item: "Traceability section absent or
not yet populated — add a ## Traceability table mapping each goal to phase(s), key tasks, and
verification method", location: "Plan overview"}`.

This dimension NEVER produces Must fix or Should fix findings. It is informational only.
