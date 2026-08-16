// GENERATED FROM plan-review.workflow.yaml — DO NOT EDIT
// emitter: grok.sh 0.3.0   pack: plan-lifecycle   spec sha: 731ee0f
// degraded: parallel → sequential (Rhai has no parallel primitive)
// degraded: parallel → sequential (Rhai has no parallel primitive)
let meta = #{
    name: "plan-review",
    description: "Deep plan review — fan six evaluation dimensions out in parallel, adversarially verify each Must-fix, then synthesize a verdict",
    whenToUse: "When a plan file needs a go/no-go verdict before implementation begins — invoked by /plan-lifecycle:plan-review and by plan-implement at the start of Phase 1.",
    phases: [
        #{ title: "Review", detail: "one agent per evaluation dimension (structure, gates, code, interfaces, traceability, pre-landed), in parallel" },
        #{ title: "Verify", detail: "adversarially refute each Must-fix finding against actual repo state" },
        #{ title: "Synthesize", detail: "dedupe findings, drop refuted Must-fixes, assign a verdict" },
    ],
};

let planFile = if args == () { () } else { args.planFile };
if planFile == () {
    complete(#{ error: "args.planFile is required" });
}

let plan = if args == () || args.plan == () { "" } else { args.plan };

let context_schema = #{
    "properties": #{
        "dimensionCount": #{ "type": "integer" },
        "dimensionDir": #{ "type": "string" },
        "dimensions": #{ "items": #{ "type": "string" }, "type": "array" },
        "preamble": #{ "type": "string" },
    },
    "required": ["dimensionDir", "preamble", "dimensions", "dimensionCount"],
    "type": "object",
};

let review_dimension_schema = #{
    "properties": #{
        "findings": #{
            "items": #{
                "properties": #{
                    "item": #{ "type": "string" },
                    "location": #{ "type": "string" },
                    "priority": #{ "enum": ["Must fix", "Should fix", "Informational"], "type": "string" },
                },
                "required": ["priority", "item", "location"],
                "type": "object",
            },
            "type": "array",
        },
    },
    "required": ["findings"],
    "type": "object",
};

let triage_schema = #{
    "properties": #{
        "allCount": #{ "type": "integer" },
        "allFindings": #{ "items": #{ "type": "object" }, "type": "array" },
        "capped": #{ "type": "boolean" },
        "dedupedCount": #{ "type": "integer" },
        "mustFix": #{ "items": #{ "type": "object" }, "type": "array" },
        "mustFixCount": #{ "type": "integer" },
    },
    "required": ["allFindings", "allCount", "mustFix", "mustFixCount", "dedupedCount", "capped"],
    "type": "object",
};

let verify_finding_schema = #{
    "properties": #{
        "item": #{ "type": "string" },
        "location": #{ "type": "string" },
        "reason": #{ "type": "string" },
        "refuted": #{ "type": "boolean" },
        "revisedPriority": #{ "enum": ["Must fix", "Should fix", "Informational", "drop"], "type": "string" },
    },
    "required": ["refuted", "reason", "revisedPriority", "item", "location"],
    "type": "object",
};

let adjust_schema = #{
    "properties": #{
        "count": #{ "type": "integer" },
        "findings": #{ "items": #{ "type": "object" }, "type": "array" },
        "heuristicVerdict": #{ "type": "string" },
    },
    "required": ["findings", "count", "heuristicVerdict"],
    "type": "object",
};

let synthesize_schema = #{
    "properties": #{
        "designConcerns": #{
            "items": #{
                "properties": #{
                    "deferHorizon": #{ "enum": ["next-session", "next-plan", "next-minor", "next-major", "open", ""], "type": "string" },
                    "item": #{ "type": "string" },
                    "owner": #{ "type": "string" },
                    "rationale": #{ "type": "string" },
                    "resolutionPath": #{ "type": "string" },
                },
                "required": ["item", "rationale", "owner", "resolutionPath", "deferHorizon"],
                "type": "object",
            },
            "type": "array",
        },
        "findings": #{
            "items": #{
                "properties": #{
                    "item": #{ "type": "string" },
                    "location": #{ "type": "string" },
                    "priority": #{ "enum": ["Must fix", "Should fix", "Informational"], "type": "string" },
                },
                "required": ["priority", "item", "location"],
                "type": "object",
            },
            "type": "array",
        },
        "verdict": #{
            "enum": ["Ready to implement", "Needs fixes before implementation", "Needs revision"],
            "type": "string",
        },
    },
    "required": ["verdict", "findings", "designConcerns"],
    "type": "object",
};

let gate_schema = #{
    "properties": #{
        "designConcerns": #{ "items": #{ "type": "object" }, "type": "array" },
        "findings": #{ "items": #{ "type": "object" }, "type": "array" },
        "promoted": #{ "type": "boolean" },
        "promotedCount": #{ "type": "integer" },
        "verdict": #{ "type": "string" },
    },
    "required": ["verdict", "findings", "designConcerns", "promoted", "promotedCount"],
    "type": "object",
};

phase("Review");

let context = agent("Run exactly this command:\n\n/opt/homebrew/bin/bash -c 'harness exec plan-review-context.sh'\n\nIt prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.", #{
    label: "context",
    phase: "Review",
    capability_mode: "read",
    output_schema: context_schema,
});
if context == () || !context.success || context.output == () {
    complete(#{
        error: "could not read the plan-review dimension briefs",
        plan: plan,
        planFile: planFile,
        status: "DISCOVER_ERROR",
        verdict: "Needs revision",
    });
}
if planFile == "" {
    complete(#{
        error: "planFile argument is absent — cannot locate the plan",
        plan: plan,
        planFile: "",
        status: "DISCOVER_ERROR",
        verdict: "Needs revision",
    });
}
if context.output.dimensionCount == 0 {
    complete(#{
        error: "no evaluation dimensions found",
        plan: plan,
        planFile: planFile,
        status: "DISCOVER_ERROR",
        verdict: "Needs revision",
    });
}

log("Reviewing plan " + plan + " across " + context.output.dimensionCount + " dimension(s)…");

let review_results = [];
for dimension in context.output.dimensions {
    let review_dimension = agent("You are an independent plan reviewer evaluating ONE dimension of a plan.\n\nThe plan file is plans/" + planFile + ".\n\nRead " + context.output.dimensionDir + "/" + dimension + ".md. Its H1 names the dimension you are\nevaluating and its body is your review brief — follow it exactly, and evaluate ONLY\nthat dimension. Where the brief says \"the plan file named in your prompt\", it means\nplans/" + planFile + ".\n\n" + context.output.preamble + "\n\nReturn findings as objects of {priority, item, location} (priority one of \"Must fix\",\n\"Should fix\", \"Informational\"); return an empty array if this dimension is clean.", #{
        label: "review:" + dimension,
        phase: "Review",
        capability_mode: "read",
        output_schema: review_dimension_schema,
    });
    if !(review_dimension == () || !review_dimension.success || review_dimension.output == ()) {
        review_results.push(review_dimension.output);
    }
}
let review = #{ results: review_results, count: review_results.len() };
if review.count == 0 {
    complete(#{
        error: "every dimension agent returned nothing",
        plan: plan,
        planFile: planFile,
        status: "AGENT_ERROR",
        verdict: "Needs revision",
    });
}

phase("Verify");

let triage = agent("Run exactly this command, feeding it the here-document that follows on standard input:\n\n/opt/homebrew/bin/bash -c 'harness exec plan-review-findings.sh' <<'HARNESS_STDIN'\n" + json_encode(review.results) + "\nHARNESS_STDIN\n\nIt prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.", #{
    label: "triage",
    phase: "Verify",
    capability_mode: "read",
    output_schema: triage_schema,
});
if triage == () || !triage.success || triage.output == () {
    complete(#{
        error: "the finding set could not be deduped",
        plan: plan,
        planFile: planFile,
        status: "TRIAGE_ERROR",
        verdict: "Needs revision",
    });
}

log(triage.output.dedupedCount + " deduped Must-fix finding(s); verifying " + triage.output.mustFixCount + ". capped=" + triage.output.capped + " — a capped run verifies the first " + triage.output.mustFixCount + " and the rest need a re-run.");

let verify_results = [];
for finding in triage.output.mustFix {
    let verify_finding = agent("You are adversarially verifying ONE \"Must fix\" finding from a plan review. Your default\nposture is skepticism: try to REFUTE it. Do not edit any files.\n\nRun `git rev-parse --show-toplevel` for ROOT. The plan file is plans/" + planFile + ".\n\nFinding: " + finding.item + "\nLocation: " + finding.location + "\n\n" + context.output.preamble + "\n\nRead the cited location in the plan and confirm every repository-state claim with the\nactual tool. Decide: is this finding real and correctly rated Must fix? Set\nrefuted=true if it is false, already satisfied, or based on a mistaken assumption. Set\nrevisedPriority to the correct priority (\"Must fix\" if it stands; \"Should\nfix\"/\"Informational\" if it is real but over-rated; \"drop\" if it is a false positive).\nGive a one-sentence reason grounded in what you verified.\n\nReturn `item` and `location` EXACTLY as given above — they are how your verdict is\nmatched back to the finding it judges.", #{
        label: "verify:" + finding.location,
        phase: "Verify",
        capability_mode: "read",
        output_schema: verify_finding_schema,
    });
    if !(verify_finding == () || !verify_finding.success || verify_finding.output == ()) {
        verify_results.push(verify_finding.output);
    }
}
let verify = #{ results: verify_results, count: verify_results.len() };

phase("Synthesize");

let adjust = agent("Run exactly this command, feeding it the here-document that follows on standard input:\n\n/opt/homebrew/bin/bash -c 'harness exec plan-review-adjust.sh' <<'HARNESS_STDIN'\n{ \"findings\": " + json_encode(triage.output.allFindings) + ", \"verdicts\": " + json_encode(verify.results) + " }\nHARNESS_STDIN\n\nIt prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.", #{
    label: "adjust",
    phase: "Synthesize",
    capability_mode: "read",
    output_schema: adjust_schema,
});
if adjust == () || !adjust.success || adjust.output == () {
    complete(#{
        error: "the verify verdicts could not be applied",
        plan: plan,
        planFile: planFile,
        status: "ADJUST_ERROR",
        verdict: "Needs revision",
    });
}

log("Synthesizing " + adjust.output.count + " adjusted finding(s)…");

let synthesize = agent("You are synthesizing a plan review from per-dimension findings, already adjusted by an\nadversarial verify pass (JSON):\n" + to_debug(adjust.output.findings) + "\n\nDeduplicate findings that describe the same issue across dimensions (keep the\nhighest-priority instance). Assign a verdict:\n- \"Needs revision\" — structural problems that require plan-level redesign.\n- \"Needs fixes before implementation\" — at least one Must fix OR Should fix remains, but no\n  redesign is warranted.\n- \"Ready to implement\" — NO Must-fix AND NO Should-fix findings remain (Informational\n  findings do not block; a plan is ready only when every actionable finding is resolved).\n\nSeparately, extract any finding that is a structural concern which CANNOT be fixed by\nediting the current plan (a gap in the overall plan sequence, a design decision that will\ncomplicate future plans) into designConcerns as\n{item, rationale, owner, resolutionPath, deferHorizon} — these are observations for future\nplanning, not Must-fix items for this plan; remove them from findings.\n\nFor each design concern, also supply:\n- owner: who is responsible (person, role, or plan slug); empty string if genuinely unknown\n- resolutionPath: how this gets fixed (prose, e.g. \"file a follow-on plan for X\"); empty\n  string if unknown\n- deferHorizon: one of next-session|next-plan|next-minor|next-major|open|'' (empty if\n  unknown)\n\nIf any of these cannot be determined from the plan context, leave them as empty strings —\nthe workflow promotes that concern to a Must-fix finding requiring author clarification.\n\nReturn {verdict, findings, designConcerns}, where findings is the consolidated\nrecommendation table as {priority, item, location} objects.", #{
    label: "synthesize",
    phase: "Synthesize",
    capability_mode: "read",
    output_schema: synthesize_schema,
});
if synthesize == () || !synthesize.success || synthesize.output == () {
    complete(#{
        designConcerns: "[]",
        findings: adjust.output.findings,
        plan: plan,
        planFile: planFile,
        status: "COMPLETE",
        verdict: adjust.output.heuristicVerdict,
    });
}

let gate = agent("Run exactly this command, feeding it the here-document that follows on standard input:\n\n/opt/homebrew/bin/bash -c 'harness exec plan-review-gate.sh' <<'HARNESS_STDIN'\n{ \"verdict\": \"" + synthesize.output.verdict + "\", \"findings\": " + json_encode(synthesize.output.findings) + ", \"designConcerns\": " + json_encode(synthesize.output.designConcerns) + " }\nHARNESS_STDIN\n\nIt prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.", #{
    label: "gate",
    phase: "Synthesize",
    capability_mode: "read",
    output_schema: gate_schema,
});
if gate == () || !gate.success || gate.output == () {
    complete(#{
        designConcerns: synthesize.output.designConcerns,
        error: "the actionability gate could not run; findings and concerns are ungated",
        findings: synthesize.output.findings,
        plan: plan,
        planFile: planFile,
        status: "GATE_ERROR",
        verdict: synthesize.output.verdict,
    });
}

log("Actionability gate: " + gate.output.promotedCount + " design concern(s) promoted to Must fix. Verdict: " + gate.output.verdict + ".");

complete(#{
    designConcerns: gate.output.designConcerns,
    findings: gate.output.findings,
    plan: plan,
    planFile: planFile,
    status: "COMPLETE",
    verdict: gate.output.verdict,
});
