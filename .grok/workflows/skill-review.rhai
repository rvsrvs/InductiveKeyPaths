// Mirror of .claude/workflows/skill-review.js — Grok Rhai port.
// Contract: .grok/workflows/README.md
let meta = #{
    name: "skill-review",
    description: "Deep skill review — compute signals, fan each enforceable rule family out to its own agent, then synthesize a verdict",
    when_to_use: "When asked to review, audit, or check a skill against enforced rules; invoked by /skill-review after capturing signals.",
    phases: [
        #{ title: "Signals", detail: "run skill-signals once; read criteria.md preamble once" },
        #{ title: "Review", detail: "one agent per enforceable rule family" },
        #{ title: "Synthesize", detail: "dedupe findings and assign a verdict" },
    ],
};

let findings_schema = #{
    "type": "object", "required": ["findings"],
    "properties": #{
        "findings": #{ "type": "array", "items": #{
            "type": "object", "required": ["priority", "item", "location"],
            "properties": #{
                "priority": #{ "type": "string" },
                "item": #{ "type": "string" },
                "location": #{ "type": "string" },
            },
        }},
    },
};

let synth_schema = #{
    "type": "object", "required": ["verdict", "findings"],
    "properties": #{
        "verdict": #{ "type": "string" },
        "findings": #{ "type": "array", "items": #{
            "type": "object", "required": ["priority", "item", "location"],
            "properties": #{
                "priority": #{ "type": "string" },
                "item": #{ "type": "string" },
                "location": #{ "type": "string" },
            },
        }},
    },
};

let signals_schema = #{
    "type": "object", "required": ["summary"],
    "properties": #{ "summary": #{ "type": "string" } },
};

let preamble_schema = #{
    "type": "object", "required": ["content"],
    "properties": #{ "content": #{ "type": "string" } },
};

let target = if args == () { () } else { args.target };
if target == () || target == "" {
    pause("verification", "Pass args.target — skill name or path to SKILL.md");
}
let skill_dir = if args == () { () } else { args.skillDir };
if skill_dir == () || skill_dir == "" {
    pause("verification", "Pass args.skillDir — absolute path to the skill-review skill directory");
}

// Signals + preamble: run the deterministic gate and read the vocabulary preamble in parallel.
// The preamble (criteria.md) is injected at the top of every per-family agent prompt so agents
// retain the two-vocabulary guard and signals key reference without reloading the full file.
phase("Signals");
let init_jobs = [
    #{
        prompt: "Run skill-signals for target '" + target + "' if the script exists at "
            + skill_dir + "/scripts/skill-signals.sh. "
            + "Summarize decision signals / graphiness / scriptability. Return {summary}. "
            + "Use tools; do not invent paths.",
        label: "signals",
        capability_mode: "read-only",
        output_schema: signals_schema,
    },
    #{
        prompt: "Read " + skill_dir + "/references/criteria.md verbatim. "
            + "Return its entire content as a plain string in the 'content' field — "
            + "no truncation, no paraphrase.",
        label: "preamble",
        capability_mode: "read-only",
        output_schema: preamble_schema,
    },
];
let init_results = parallel(init_jobs);
let sig = init_results[0];
let preamble_result = init_results[1];
let sig_text = if sig != () && sig.success && sig.output != () { sig.output.summary } else { "(no signals)" };
let preamble_text = if preamble_result != () && preamble_result.success && preamble_result.output != () { preamble_result.output.content } else { "" };

phase("Review");
// Enforceable rule families — keys are the filenames under references/rules/.
// Not the four quality dimensions (discoverability / usability / token efficiency / improvability).
let RULE_FAMILIES = [
    #{ key: "structure",             title: "Structure" },
    #{ key: "sdo",                   title: "Description (SDO)" },
    #{ key: "body-style",            title: "Body style" },
    #{ key: "body-content",          title: "Body content" },
    #{ key: "interface",             title: "Interface over examples" },
    #{ key: "resources",             title: "Bundled-resource focus and altitude" },
    #{ key: "graphy-ness",           title: "Workflow shape (graphy-ness)" },
    #{ key: "scriptability",         title: "Scriptability" },
    #{ key: "decomposition",         title: "Decomposition" },
    #{ key: "verification-trigger",  title: "Verification-trigger reliability" },
    #{ key: "portability",           title: "Portability" },
    #{ key: "test-coverage",         title: "Test coverage" },
    #{ key: "plan-projection-sync",  title: "Plan-projection sync" },
];
let jobs = [];
for d in RULE_FAMILIES {
    let p = "Deep skill review — ONE enforceable rule family: " + d.title + ".\n";
    p += "Target: " + target + "\n";
    p += "Vocabulary guard and signals key reference:\n" + preamble_text + "\n\n";
    p += "Signals: " + sig_text + "\n";
    p += "Read " + skill_dir + "/references/rules/" + d.key + ".md — the rule for '" + d.title + "'.\n";
    p += "Apply only this rule family's thresholds. Do not score quality dimensions ";
    p += "(discoverability, usability, token efficiency, improvability).\n";
    p += "Return findings {priority,item,location}; empty array if clean.\n";
    jobs.push(#{
        prompt: p,
        label: "rule:" + d.key,
        capability_mode: "read-only",
        output_schema: findings_schema,
    });
}
let results = parallel(jobs);
let all_f = [];
for r in results {
    if r != () && r.success && r.output != () && r.output.findings != () {
        for f in r.output.findings { all_f.push(f); }
    }
}

phase("Synthesize");
let sp = "Synthesize skill-review findings. Verdict Ready|Needs fixes|Needs redesign.\n";
sp += "Target: " + target + "\nFindings count: " + all_f.len().to_string() + "\n";
let n = 0;
for f in all_f {
    if n >= 30 { break; }
    sp += "- [" + f.priority + "] " + f.item + "\n";
    n += 1;
}
sp += "Return {verdict, findings}.";
let synth = agent(sp, #{
    label: "synthesize",
    capability_mode: "read-only",
    output_schema: synth_schema,
});

if synth == () || !synth.success || synth.output == () {
    complete(#{ verdict: "Needs fixes", findings: all_f, target: target });
}
complete(#{
    verdict: synth.output.verdict,
    findings: synth.output.findings,
    target: target,
});
