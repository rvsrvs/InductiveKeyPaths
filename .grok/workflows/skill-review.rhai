// Mirror of .claude/workflows/skill-review.js — Grok Rhai port.
// Contract: .grok/workflows/README.md
let meta = #{
    name: "skill-review",
    description: "Deep skill review — compute signals, fan each enforceable rule family out to its own agent, then synthesize a verdict",
    phases: [
        #{ title: "Signals", detail: "run skill-signals once for the target" },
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

let target = if args == () { () } else { args.target };
if target == () || target == "" {
    pause("verification", "Pass args.target — skill name or path to SKILL.md");
}

phase("Signals");
let sig = agent(
    "Run skill-signals for target '" + target + "' if the script exists under "
        + ".claude/skills/skill-review/scripts/ (or project equivalent). "
        + "Summarize decision signals / graphiness / scriptability. Return {summary}. "
        + "Use tools; do not invent paths.",
    #{ label: "signals", capability_mode: "read-only", output_schema: signals_schema }
);
let sig_text = if sig != () && sig.success && sig.output != () { sig.output.summary } else { "(no signals)" };

phase("Review");
// Enforceable rule families — order matches ## sections in criteria.md (excluding Verdict).
// Not the four quality dimensions (discoverability / usability / token efficiency / improvability).
let rules = [
    "Structure",
    "Description (SDO)",
    "Body style",
    "Body content",
    "Interface over examples",
    "Bundled-resource focus and altitude",
    "Workflow shape (graphy-ness)",
    "Complexity (scriptability + decomposition)",
    "Verification-trigger reliability",
];
let jobs = [];
for d in rules {
    let p = "Deep skill review — ONE enforceable rule family: " + d + ".\n";
    p += "Target: " + target + "\nSignals: " + sig_text + "\n";
    p += "Read .claude/skills/skill-review/references/criteria.md and the target SKILL.md.\n";
    p += "Apply only this rule family's thresholds. Do not score quality dimensions ";
    p += "(discoverability, usability, token efficiency, improvability).\n";
    p += "Return findings {priority,item,location}; empty array if clean.\n";
    jobs.push(#{
        prompt: p,
        label: "rule",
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
