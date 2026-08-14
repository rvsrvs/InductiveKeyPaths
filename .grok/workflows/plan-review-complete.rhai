// Mirror of .claude/workflows/plan-review-complete.js — Grok Rhai port.
// File concerns via parallel() over args (not agent arrays). Apply is one agent.
// Contract: .grok/workflows/README.md
let meta = #{
    name: "plan-review-complete",
    description: "Post-review completion: file design-concern bugs in parallel then (optionally) apply findings, sync to git-bug, import/reimport, and commit",
    phases: [
        #{ title: "File", detail: "file a design bug per designConcern (parallel fan-out)" },
        #{ title: "Apply", detail: "apply findings to the plan file, import/reimport into git-bug, update INDEX.md if new, and commit" },
    ],
};

let apply_schema = #{
    "type": "object",
    "required": ["applied", "skipped", "committed"],
    "properties": #{
        "applied": #{ "type": "array", "items": #{ "type": "string" } },
        "skipped": #{ "type": "array", "items": #{ "type": "string" } },
        "committed": #{ "type": "boolean" },
    },
};

let plan_file = if args == () { () } else { args.planFile };
let plan = if args == () || args.plan == () { "" } else { args.plan };
let apply_findings = args != () && args.apply == true;

if plan_file == () || plan_file == "" {
    log("plan-review-complete: planFile argument is absent — nothing to do");
    complete(#{ status: "DISCOVER_ERROR", reason: "planFile is required" });
}

phase("File");

let concerns = [];
if args != () && args.designConcerns != () && type_of(args.designConcerns) == "array" {
    concerns = args.designConcerns;
}

if concerns.len() == 0 {
    log("No design concerns to file");
} else {
    log("Filing design concern(s) as git-bug issues");
    let jobs = [];
    let n = concerns.len();
    if n > 10 { n = 10; }
    let i = 0;
    while i < n {
        let dc = concerns[i];
        let item = if dc != () && dc.item != () { dc.item } else { "(untitled)" };
        let rationale = if dc != () && dc.rationale != () { dc.rationale } else { "" };
        let fp = "";
        fp += "File a design concern bug from the plan-review of \"" + plan + "\".\n\n";
        fp += "Item: " + item + "\n";
        fp += "Rationale: " + rationale + "\n\n";
        fp += "Use issue-create.sh --kind bug --force-create with:\n";
        fp += "  --title 'design concern (" + plan + "): <first 60 chars of item>'\n";
        fp += "  --owner plan-review\n";
        fp += "  --resolution-path 'Address in a later plan or explicitly decline.'\n";
        fp += "  --defer-horizon next-plan\n";
        fp += "  --label design --label deferred\n";
        fp += "  --body 'Design concern surfaced during plan-review of " + plan + ".'\n";
        fp += "Return the bug ID. Do not close it.";
        jobs.push(#{
            prompt: fp,
            label: "file:" + i.to_string(),
            phase: "File",
            capability_mode: "execute",
        });
        i += 1;
    }
    parallel(jobs);
}

phase("Apply");

if !apply_findings {
    log("Apply not requested — design bugs filed; returning COMPLETE");
    complete(#{ status: "COMPLETE", applied: [], skipped: [], committed: false });
}

let findings = [];
if args != () && args.findings != () && type_of(args.findings) == "array" {
    findings = args.findings;
}

let apply_p = "";
if findings.len() > 0 {
    apply_p += "Apply the following findings to the plan file \"" + plan_file + "\".\n";
    apply_p += "Skip any finding that requires judgment — list it in skipped, do not guess.\n\n";
    let j = 0;
    let fj = findings.len();
    if fj > 20 { fj = 20; }
    while j < fj {
        let f = findings[j];
        let pri = if f != () && f.priority != () { f.priority } else { "?" };
        let item = if f != () && f.item != () { f.item } else { "" };
        let loc = if f != () && f.location != () { f.location } else { "" };
        apply_p += (j + 1).to_string() + ". [" + pri + "] " + item + " Location: " + loc + "\n";
        j += 1;
    }
    apply_p += "\n";
} else {
    apply_p += "Findings were already applied by the caller — skip the edit step (applied=[], skipped=[]).\n\n";
}

apply_p += "Then sync to git-bug and commit (brew bash 5):\n";
apply_p += "1. REPO=$(git rev-parse --show-toplevel)\n";
apply_p += "   eval \"$(/opt/homebrew/bin/bash \"$REPO/.claude/scripts/plan-resolve.sh\" \"" + plan + "\")\"\n";
apply_p += "2a. If SOURCE=gitbug: plan-reimport.sh --file \"" + plan_file + "\"\n";
apply_p += "2b. If SOURCE=file: plan-import.sh import --file \"" + plan_file + "\"\n";
apply_p += "    Do not stage plans/INDEX.md on a feature branch.\n";
apply_p += "3. Commit via .claude/skills/git-commit/SKILL.md.\n";
apply_p += "   Files: " + plan_file + "\n";
if findings.len() > 0 {
    apply_p += "   Title: Plan " + plan + " — register reviewed plan (plan-review passed)\n";
} else {
    apply_p += "   Title: plan-review: sync and commit " + plan + " (findings applied by caller)\n";
}
apply_p += "Return applied[], skipped[], committed.";

let ar = agent(apply_p, #{
    label: "apply-sync-commit",
    phase: "Apply",
    capability_mode: "all",
    output_schema: apply_schema,
});

if ar == () || !ar.success || ar.output == () {
    complete(#{ status: "APPLY_ERROR", applied: [], skipped: [], committed: false });
}

complete(#{
    status: "COMPLETE",
    applied: ar.output.applied,
    skipped: ar.output.skipped,
    committed: ar.output.committed == true,
});
