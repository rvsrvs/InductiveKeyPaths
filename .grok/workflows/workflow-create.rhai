// Mirror of .claude/workflows/workflow-create.js — Grok Rhai port.
// Contract: .grok/workflows/README.md
// Host N/A: pipeline() not available — sequential agents used instead.
let meta = #{
    name: "workflow-create",
    description: "Author a new .claude/workflows/*.js script from a stated orchestration intent. When NOT to use: write the script directly in a single-agent session when the script is short or its shape is immediately obvious — this workflow adds value only when the author→review boundary benefits from checkpointing and structured output.",
    when_to_use: "When asked to create or scaffold a new workflow script and the intent is non-trivial.",
    phases: [
        #{ title: "Author", detail: "confirm workflow shape, draft meta/schemas, write script body" },
        #{ title: "Review", detail: "run /workflow-review on the new script and fix findings" },
        #{ title: "Wrap", detail: "create a trigger skill wrapper (only when args.wrap is true)" },
    ],
};

let author_schema = #{
    "type": "object",
    "required": ["isWorkflowShaped", "reason"],
    "properties": #{
        "isWorkflowShaped": #{ "type": "boolean" },
        "reason": #{ "type": "string" },
        "workflowName": #{ "type": "string" },
        "scriptPath": #{ "type": "string" },
        "phasesCount": #{ "type": "integer" },
        "controlFlow": #{ "type": "string" },
    },
};

let review_schema = #{
    "type": "object",
    "required": ["pass"],
    "properties": #{
        "pass": #{ "type": "boolean" },
        "findingsFixed": #{ "type": "integer" },
        "remainingFindings": #{ "type": "array", "items": #{ "type": "string" } },
    },
};

let wrap_schema = #{
    "type": "object",
    "required": ["wrapped"],
    "properties": #{
        "wrapped": #{ "type": "boolean" },
        "skillPath": #{ "type": "string" },
    },
};

let intent = if args == () { () } else { args.intent };
let wrap = if args == () { false } else if args.wrap == () { false } else { args.wrap };

if intent == () || intent == "" {
    pause("verification", "Pass args.intent — description of the orchestration to build");
}

phase("Author");
let author_result = agent(
    "Author a new .claude/workflows/*.js script for the following intent:\n\n\"" + intent + "\"\n\nSteps:\n1. Assess whether the work is genuinely workflow-shaped (fan-out over independent items, find->verify->synthesize, loop-until-dry). If not, set isWorkflowShaped=false and explain in reason.\n2. Draft the meta literal: name, description (must include a When-NOT-to-use clause), optional whenToUse (Claude JS) or when_to_use (Grok Rhai), and phases array. Pure literal — no variables, spreads, or function calls.\n3. Pick control-flow shape: pipeline() by default; parallel() only when a barrier is genuinely needed.\n4. Define a JSON Schema for every agent() call whose result is consumed as structured data.\n5. Write the complete script body to .claude/workflows/<name>.js following all rules in .claude/skills/workflow-create/references/authoring-rules.md.\n\nReturn your assessment including the path where the script was written.",
    #{ label: "author", output_schema: author_schema }
);

if author_result == () || !author_result.success || author_result.output == () {
    complete(#{ status: "AGENT_ERROR", phase: "Author" });
}
let ar = author_result.output;

if !ar.isWorkflowShaped {
    complete(#{ status: "NOT_WORKFLOW_SHAPED", reason: ar.reason });
}

phase("Review");
let review_result = agent(
    "Run /workflow-review on " + ar.scriptPath + ". Fix all findings before returning. Report whether it passes and how many findings were fixed.",
    #{ label: "review", output_schema: review_schema }
);

if review_result == () || !review_result.success || review_result.output == () {
    complete(#{ status: "AGENT_ERROR", phase: "Review" });
}
let rr = review_result.output;

if !rr.pass {
    let remaining = if rr.remainingFindings == () { [] } else { rr.remainingFindings };
    complete(#{ status: "REVIEW_FAILED", findings: remaining });
}

if !wrap {
    complete(#{ status: "COMPLETE", scriptPath: ar.scriptPath });
}

phase("Wrap");
let wrap_result = agent(
    "Create a thin trigger skill for the workflow at " + ar.scriptPath + ". Follow the wrap recipe at .claude/skills/workflow-promote/references/wrap-recipe.md. The skill must: (1) run the pre-flight gate, (2) parse any args, (3) invoke the Workflow tool by name with those args, (4) handle the returned status object. Return whether the skill was created and its path.",
    #{ label: "wrap", output_schema: wrap_schema }
);

if wrap_result == () || !wrap_result.success || wrap_result.output == () {
    complete(#{ status: "AGENT_ERROR", phase: "Wrap" });
}
let wr = wrap_result.output;

complete(#{ status: "COMPLETE", scriptPath: ar.scriptPath, skillPath: wr.skillPath });
