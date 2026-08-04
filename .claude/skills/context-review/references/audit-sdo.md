# Audit criteria: SDO (Skill Description Observability)

**The SDO test**: Does this description tell me *when* to trigger the skill, or *what* it does? If it tells you what it does, agents skip the skill body and run a degraded version.

**Must fix** if the description:

- Does not begin with "This skill should be used when" (must be third-person trigger form).
- Contains workflow steps, output format claims, or tool names used internally.
- Contains capability lists: "supports X, Y, Z"; "reads, creates, searches, manages".
- Uses HOW/WHAT verbs as the primary claim: "Produces", "Returns", "Runs", "Executes", "Verifies", "Checks", "Generates" — unless the phrase is "when X produces unexpected results" (observable predicate, not a capability claim).
- Exceeds 500 characters.

**Should fix** if:

- Nuance clauses dilute the trigger: "unless X", "except when Y", "or for Z".
- Description is vague enough that any task could match it (too broad to be selective).
- First-person or imperative form: "Use when…", "Invoke to…".

**Informational** if:

- Description is valid but could be tightened to an observable predicate (a state the user can see, not an action they intend to take).
