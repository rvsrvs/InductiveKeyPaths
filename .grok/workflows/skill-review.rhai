// GENERATED FROM skill-review.workflow.yaml — DO NOT EDIT
// emitter: grok.sh 0.3.0   pack: meta   spec sha: f617f94
// degraded: parallel → sequential (Rhai has no parallel primitive)
let meta = #{
    name: "skill-review",
    description: "Deep skill review — compute signals, fan each enforceable rule family out to its own agent, then synthesize a verdict",
    whenToUse: "When asked to review, audit, or check a skill against enforced rules; invoked by /meta:skill-review after capturing signals.",
    phases: [
        #{ title: "Signals", detail: "read the rule-family list and the vocabulary preamble, and run skill-signals.sh once" },
        #{ title: "Review", detail: "one agent per enforceable rule family, in parallel" },
        #{ title: "Synthesize", detail: "dedupe findings and assign a verdict" },
    ],
};

let target = if args == () { () } else { args.target };
if target == () {
    complete(#{ error: "args.target is required" });
}

let context_schema = #{
    "properties": #{
        "families": #{ "items": #{ "type": "string" }, "type": "array" },
        "familyCount": #{ "type": "integer" },
        "preamble": #{ "type": "string" },
        "skillDir": #{ "type": "string" },
    },
    "required": ["skillDir", "preamble", "families", "familyCount"],
    "type": "object",
};

let review_family_schema = #{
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

let synthesize_schema = #{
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
        "verdict": #{ "enum": ["Ready", "Needs fixes", "Needs redesign"], "type": "string" },
    },
    "required": ["verdict", "findings"],
    "type": "object",
};

phase("Signals");

let context = agent("Run exactly this command:\n\n/opt/homebrew/bin/bash -c 'harness exec skill-review-context.sh'\n\nIt prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.", #{
    label: "context",
    phase: "Signals",
    capability_mode: "read",
    output_schema: context_schema,
});
if context == () || !context.success || context.output == () {
    complete(#{ error: "could not read the skill-review rule families", target: target, verdict: "Needs fixes" });
}
if context.output.familyCount == 0 {
    complete(#{ error: "no enforceable rule families found", target: target, verdict: "Needs fixes" });
}

let signals = agent("Run exactly this command:\n\n/opt/homebrew/bin/bash -c 'harness exec skill-signals.sh \"" + target + "\"'\n\nReturn its output unchanged. Do not decide anything yourself and do not reinterpret it.", #{
    label: "signals",
    phase: "Signals",
    capability_mode: "read",
});
if signals == () || !signals.success || signals.output == () {
    complete(#{ error: "signals script failed", target: target, verdict: "Needs fixes" });
}

log("Reviewing " + target + " against " + context.output.familyCount + " enforceable rule family(ies).");

phase("Review");

let review_results = [];
for family in context.output.families {
    let review_family = agent("You are an independent skill reviewer evaluating ONE enforceable rule family of a skill.\n\nVocabulary guard and signals key reference:\n" + context.output.preamble + "\n\nStandard references, load only if your rule family needs them:\n  " + context.output.skillDir + "/../skill-creator/SKILL.md\n  " + context.output.skillDir + "/../skill-creator/references/sdo.md\n  " + context.output.skillDir + "/../skill-creator/references/failure-type-matching.md\n\nTarget skill: " + target + ". Read its SKILL.md; for the resource rule also read every\nfile under its references/, scripts/, assets/.\n\nDeterministic signals already computed for this skill — use as your objective basis:\n" + signals.output + "\n\nRead " + context.output.skillDir + "/references/rules/" + family + ".md. Its H1 names the rule family\nyou are evaluating; evaluate ONLY that one. Apply that family's thresholds to the\nsignals and the skill text, and confirm each candidate against the text before flagging\nit. Do not score the four quality dimensions (discoverability, usability, token\nefficiency, improvability) — those are authoring trade-offs in skill-creator, not gates.\n\nReturn findings as objects of {priority, item, location}; return an empty array if the\nrule family is clean.", #{
        label: "review:" + family,
        phase: "Review",
        capability_mode: "read",
        output_schema: review_family_schema,
    });
    if !(review_family == () || !review_family.success || review_family.output == ()) {
        review_results.push(review_family.output);
    }
}
let review = #{ results: review_results, count: review_results.len() };
if review.count == 0 {
    complete(#{ error: "every rule-family reviewer returned nothing", target: target, verdict: "Needs fixes" });
}

phase("Synthesize");

let synthesize = agent("You are synthesizing a skill review from per-rule-family findings (JSON):\n" + to_debug(review.results) + "\n\nDeduplicate findings that describe the same issue across rule families. Assign a verdict:\n- \"Needs redesign\" when the skill needs fundamental restructuring (several Must-fix\n  structural issues, or body far over budget with pervasive map-not-a-manual problems).\n- \"Needs fixes\" when there is at least one Must fix but no redesign is warranted.\n- \"Ready\" when there are no Must-fix findings.\nDo not invent findings for the four quality dimensions (discoverability, usability, token\nefficiency, improvability).\nReturn {verdict, findings}, where findings is the consolidated recommendation table as\n{priority, item, location} objects.", #{
    label: "synthesize",
    phase: "Synthesize",
    capability_mode: "read",
    output_schema: synthesize_schema,
});
if synthesize == () || !synthesize.success || synthesize.output == () {
    complete(#{
        error: "the synthesizing agent returned nothing; findings are unconsolidated",
        findings: review.results,
        target: target,
        verdict: "Needs fixes",
    });
}

complete(#{ findings: synthesize.output.findings, target: target, verdict: synthesize.output.verdict });
