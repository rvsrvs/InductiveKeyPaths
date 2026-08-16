// GENERATED FROM workflow-create.workflow.yaml — DO NOT EDIT
// emitter: grok.sh 0.3.0   pack: meta   spec sha: f725aa3
let meta = #{
    name: "workflow-create",
    description: "Author a new workflow spec from a stated orchestration intent. When NOT to use: write the script directly in a single-agent session when the script is short or its shape is immediately obvious — this workflow adds value only when the author→review boundary benefits from checkpointing and structured output.",
    whenToUse: "When asked to create or scaffold a new workflow script and the intent is non-trivial. Invoke via /meta:workflow-create; do not call directly.",
    phases: [
        #{ title: "Author", detail: "confirm workflow shape, draft meta/schemas, write script body" },
        #{ title: "Review", detail: "run /meta:workflow-review on the new script and fix findings" },
        #{ title: "Wrap", detail: "create a trigger skill wrapper (only when args.wrap is true)" },
    ],
};

let intent = if args == () { () } else { args.intent };
if intent == () {
    complete(#{ error: "args.intent is required" });
}

let wrap = if args == () || args.wrap == () { false } else { args.wrap };

let author_schema = #{
    "properties": #{
        "controlFlow": #{ "type": "string" },
        "isWorkflowShaped": #{ "type": "boolean" },
        "phasesCount": #{ "type": "integer" },
        "reason": #{ "type": "string" },
        "scriptPath": #{ "type": "string" },
        "workflowName": #{ "type": "string" },
    },
    "required": ["isWorkflowShaped", "reason"],
    "type": "object",
};

let review_schema = #{
    "properties": #{
        "findingsFixed": #{ "type": "integer" },
        "pass": #{ "type": "boolean" },
        "remainingFindings": #{ "items": #{ "type": "string" }, "type": "array" },
    },
    "required": ["pass", "findingsFixed", "remainingFindings"],
    "type": "object",
};

let wrap_skill_schema = #{
    "properties": #{ "skillPath": #{ "type": "string" }, "wrapped": #{ "type": "boolean" } },
    "required": ["wrapped"],
    "type": "object",
};

phase("Author");

let author = agent("Author a new workflow script for the following intent:\n\n\"" + intent + "\"\n\nSteps:\n1. Assess whether the work is genuinely workflow-shaped (fan-out over independent items,\n   find→verify→synthesize, loop-until-dry). If not, set isWorkflowShaped=false and explain\n   in reason.\n2. Draft the meta literal: name, description (must include a When-NOT-to-use clause),\n   optional whenToUse, and phases array. Pure literal — no variables, spreads, or function\n   calls.\n3. Pick control-flow shape: pipeline() by default; parallel() only when a barrier is\n   genuinely needed.\n4. Define a JSON Schema for every agent() call whose result is consumed as structured data.\n5. Write the complete script body, following every rule in the `meta:workflow-create`\n   skill's references/authoring-rules.md.\n\nReturn your assessment including the path where the script was written.", #{
    label: "author",
    phase: "Author",
    capability_mode: "write",
    output_schema: author_schema,
});
if author == () || !author.success || author.output == () {
    complete(#{ phase: "Author", status: "AGENT_ERROR" });
}
if !author.output.isWorkflowShaped {
    complete(#{ reason: author.output.reason, status: "NOT_WORKFLOW_SHAPED" });
}

log("Script authored: " + author.output.scriptPath + " (" + author.output.controlFlow + ", " + author.output.phasesCount + " phase(s))");

phase("Review");

let review = agent("Run /meta:workflow-review on " + author.output.scriptPath + ". Fix all findings before returning. Report whether it passes, how many findings were fixed, and list any that remain (an empty list when none do).", #{
    label: "review",
    phase: "Review",
    capability_mode: "write",
    output_schema: review_schema,
});
if review == () || !review.success || review.output == () {
    complete(#{ phase: "Review", status: "AGENT_ERROR" });
}
if !review.output.pass {
    complete(#{ findings: review.output.remainingFindings, status: "REVIEW_FAILED" });
}
if !wrap {
    complete(#{ scriptPath: author.output.scriptPath, status: "COMPLETE" });
}

log("Review: pass (" + review.output.findingsFixed + " finding(s) fixed)");

phase("Wrap");

let wrap_skill = agent("Create a thin trigger skill for the workflow at " + author.output.scriptPath + ". Follow the wrap recipe\nin the `meta:workflow-promote` skill's references/wrap-recipe.md. The skill must: (1) run the\npre-flight gate, (2) parse any args, (3) invoke the Workflow tool by name with those args,\n(4) handle the returned status object. Return whether the skill was created and its path.", #{
    label: "wrap_skill",
    phase: "Wrap",
    capability_mode: "write",
    output_schema: wrap_skill_schema,
});
if wrap_skill == () || !wrap_skill.success || wrap_skill.output == () {
    complete(#{ phase: "Wrap", status: "AGENT_ERROR" });
}

let select_1 = if wrap_skill.output.wrapped { wrap_skill.output.skillPath } else { "skipped" };
log("Skill wrapper written: " + select_1);

complete(#{
    scriptPath: author.output.scriptPath,
    skillPath: wrap_skill.output.skillPath,
    status: "COMPLETE",
});
