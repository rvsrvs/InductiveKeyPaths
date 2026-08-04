# Interface over examples

Prefer an expressive interface — a WHEN-only `description:`, precise parameter/field naming,
and structural hints — over embedded usage-example blocks that must be maintained in lockstep
with the skill. Flag an example block the interface or description could replace as **Should
fix**, recommending the interface change instead. This is advisory: an example that conveys
non-redundant structure the interface cannot express earns its tokens and is kept; never flag
it as **Must fix**. See `coding-standards` → `references/context/01-ContextEngineering.md` §18.6.
