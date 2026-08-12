// Mirror of .claude/workflows/plan-review.js — Grok Rhai port.
// Contract: .grok/workflows/README.md
let meta = #{
    name: "plan-review",
    description: "Deep plan review — fan six evaluation dimensions out in parallel, adversarially verify each Must-fix, then synthesize a verdict",
    phases: [
        #{ title: "Review", detail: "one agent per evaluation dimension" },
        #{ title: "Verify", detail: "adversarially refute each Must-fix" },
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

let verify_schema = #{
    "type": "object", "required": ["refuted", "reason", "revisedPriority"],
    "properties": #{
        "refuted": #{ "type": "boolean" },
        "reason": #{ "type": "string" },
        "revisedPriority": #{ "type": "string" },
    },
};

let synth_schema = #{
    "type": "object", "required": ["verdict", "findings", "designConcerns"],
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
        "designConcerns": #{ "type": "array", "items": #{
            "type": "object", "required": ["item", "rationale", "owner", "resolutionPath", "deferHorizon"],
            "properties": #{
                "item": #{ "type": "string" },
                "rationale": #{ "type": "string" },
                "owner": #{ "type": "string" },
                "resolutionPath": #{ "type": "string" },
                "deferHorizon": #{ "type": "string" },
            },
        }},
    },
};

let plan_file = if args == () { () } else { args.planFile };
let plan = if args == () { () } else { args.plan };
if plan_file == () || plan_file == "" {
    log("plan-review: planFile argument is absent — halting");
    complete(#{ status: "DISCOVER_ERROR", verdict: "Needs revision", findings: [], designConcerns: [], plan: plan });
}

let verify_preamble = "If any finding depends on repository state, confirm it with the actual tool (Read, Grep) before flagging. Do not assume; verify.\nNEVER bare-invoke `git bug` — concurrent unserialized git-bug reads deadlock the shared store (this hangs the whole review). If you need to run a bare `git bug <subcommand>` yourself, wrap ONLY that command in the shared store lock:\n  source \"$(git rev-parse --show-toplevel)/.claude/scripts/lib/gitbug-store-lock.sh\" && with_store_lock git bug <subcommand> …\nTo resolve a plan's git-bug identity/state, call .claude/scripts/plan-resolve.sh DIRECTLY and UNWRAPPED — e.g. `/opt/homebrew/bin/bash .claude/scripts/plan-resolve.sh <plan-id>`. This script and its siblings (plan-bug-enumerate.sh, plan-project.sh) already acquire the store lock internally. NEVER wrap one of these helper scripts in `with_store_lock` yourself — nesting a second with_store_lock around a script that already takes the lock is a self-deadlock (the outer lock never releases because it is waiting on the inner call, which is waiting on the outer lock) and does not resolve on its own; it will stall this dimension for the rest of its turn budget. with_store_lock is for a bare `git bug` subcommand ONLY, never for a script.\n\n";

phase("Review");
let dim_jobs = [];
let dims = [
    #{ key: "structure", title: "Structure + Rule consistency",
       extra: "Read plan-create SKILL, plan-template, README.md, and the plan. Check required sections. Judge presence by CONTENT, not literal headings — plan files are plan-project.sh-generated projections. Do not open plan-project.sh or read sibling plans to infer heading conventions; that is out of scope. Return findings {priority,item,location}." },
    #{ key: "gates", title: "Phase gates + Exports phase",
       extra: "Read phase-gate.md and the plan. Verify code-writing phases have gates; docs may N/A Swift cats. Return findings." },
    #{ key: "code", title: "Code examples",
       extra: "Check every fenced code block for temporal comments, compilability, naming, prohibited constructs. Return findings." },
    #{ key: "interfaces", title: "Interfaces + placeholders",
       extra: "Placeholder scan (TBD/TODO=Must fix). Interface Consumes/Produces consistency. Return findings." },
    #{ key: "traceability", title: "Traceability",
       extra: "Check whether the plan includes a Traceability section mapping each goal to phase(s), key tasks, and verification method. If present and populated: empty findings. If absent/empty/placeholder-only: return ONE Informational finding. Never produce Must fix or Should fix for this dimension." },
];
for d in dims {
    let p = "You are an independent plan reviewer. Do not edit any files.\n\n";
    p += "Plan file: " + plan_file + "\n";
    p += "Dimension: " + d.title + "\n\n";
    p += d.extra + "\n\n";
    p += verify_preamble;
    p += "Return findings as {priority, item, location} with priority Must fix|Should fix|Informational. Empty array if clean.";
    dim_jobs.push(#{
        prompt: p,
        label: "review:" + d.key,
        capability_mode: "read-only",
        output_schema: findings_schema,
    });
}
let reviews = parallel(dim_jobs);

let all_findings = [];
for r in reviews {
    if r != () && r.success && r.output != () && r.output.findings != () {
        for f in r.output.findings { all_findings.push(f); }
    }
}

// Collect Must-fix for verify
let must_fix = [];
for f in all_findings {
    if f.priority == "Must fix" { must_fix.push(f); }
}

phase("Verify");
let adjusted = [];
if must_fix.len() == 0 {
    for f in all_findings { adjusted.push(f); }
} else {
    let vjobs = [];
    for f in must_fix {
        let vp = "You are adversarially verifying ONE Must fix finding. Try to REFUTE it. Do not edit files.\n\n";
        vp += "Plan: " + plan_file + "\n";
        vp += "Finding: " + f.item + "\nLocation: " + f.location + "\n\n";
        vp += verify_preamble;
        vp += "Set refuted=true if false/already satisfied. revisedPriority: Must fix|Should fix|Informational|drop.";
        vjobs.push(#{
            prompt: vp,
            label: "verify",
            capability_mode: "read-only",
            output_schema: verify_schema,
        });
    }
    let verdicts = parallel(vjobs);
    // Non-must pass through; must apply verify results by index order
    let mi = 0;
    for f in all_findings {
        if f.priority != "Must fix" {
            adjusted.push(f);
        } else {
            let v = verdicts[mi];
            mi += 1;
            if v == () || !v.success || v.output == () {
                adjusted.push(f);
            } else if v.output.refuted == true {
                if v.output.revisedPriority != "drop" {
                    adjusted.push(#{ priority: v.output.revisedPriority, item: f.item, location: f.location });
                }
            } else {
                adjusted.push(f);
            }
        }
    }
}

phase("Synthesize");
let synth_prompt = "Synthesize a plan review from adjusted findings (JSON below). Deduplicate. Assign verdict: Ready to implement (no Must/Should), Needs fixes before implementation, or Needs revision. Extract designConcerns that cannot be fixed by editing this plan as {item, rationale, owner, resolutionPath, deferHorizon}.\n\n";
synth_prompt += "For each design concern supply: owner (person/role/plan-slug; empty string if unknown), resolutionPath (how to fix; empty string if unknown), deferHorizon (next-session|next-plan|next-minor|next-major|open|''; empty if unknown). The workflow will promote empty-field concerns to Must-fix findings.\n\n";
synth_prompt += "Findings JSON (summary — use judgment):\n";
// Cap size: list count only + first few
synth_prompt += "Count=" + all_findings.len().to_string() + " adjusted=" + adjusted.len().to_string() + "\n";
let listed = 0;
for f in adjusted {
    if listed >= 40 { break; }
    synth_prompt += "- [" + f.priority + "] " + f.item + " @ " + f.location + "\n";
    listed += 1;
}
synth_prompt += "\nReturn {verdict, findings, designConcerns}.";

let synth = agent(synth_prompt, #{
    label: "synthesize",
    capability_mode: "read-only",
    output_schema: synth_schema,
});

if synth == () || !synth.success || synth.output == () {
    let has_blocking = false;
    for f in adjusted {
        if f.priority == "Must fix" || f.priority == "Should fix" { has_blocking = true; }
    }
    let v = if has_blocking { "Needs fixes before implementation" } else { "Ready to implement" };
    complete(#{
        status: "COMPLETE",
        verdict: v,
        findings: adjusted,
        designConcerns: [],
        plan: plan,
        planFile: plan_file,
    });
}

// Actionability gate: promote design concerns with empty fields to Must-fix.
let resolved_concerns = [];
let promoted_findings = synth.output.findings;
let promoted = false;
for concern in synth.output.designConcerns {
    if concern.owner == "" || concern.resolutionPath == "" || concern.deferHorizon == "" {
        promoted_findings.push(#{
            priority: "Must fix",
            item: "Design concern \"" + concern.item + "\" cannot be actionably filed — supply owner, resolution path, and defer horizon before this plan can proceed.",
            location: "plan-review: actionability gate",
        });
        promoted = true;
    } else {
        resolved_concerns.push(concern);
    }
}
let final_verdict = if promoted && synth.output.verdict == "Ready to implement" {
    "Needs fixes before implementation"
} else {
    synth.output.verdict
};

complete(#{
    status: "COMPLETE",
    verdict: final_verdict,
    findings: promoted_findings,
    designConcerns: resolved_concerns,
    plan: plan,
    planFile: plan_file,
});
