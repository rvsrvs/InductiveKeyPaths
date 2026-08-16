// Mirror of .claude/workflows/issue-compliance-check.js — Grok Rhai port.
// Orchestration only: the compliance rules live in .claude/scripts/issue-compliance-eval.sh,
// which both dialects call, so Rhai's lack of regex no longer forces the rule into prose.
// Contract: .grok/workflows/README.md
let meta = #{
    name: "issue-compliance-check",
    description: "Check one open bug for actionability compliance (Owner: body line, Resolution: body line, horizon:* label). Writes needs-actionability if non-compliant, compliance-ok if compliant. Returns { bugId, action, reason }.",
    phases: [
        #{ title: "Check", detail: "evaluate compliance deterministically via issue-compliance-eval.sh, then write the appropriate label under store lock" },
    ],
};

// The script's §7.5 contract. state ∈ already-flagged | already-ok | compliant | non-compliant | error.
let eval_schema = #{
    "type": "object",
    "required": ["bugId", "state", "hasOwner", "hasResolution", "hasHorizon", "missing", "reason"],
    "properties": #{
        "bugId": #{ "type": "string" },
        "state": #{ "type": "string" },
        "hasOwner": #{ "type": "boolean" },
        "hasResolution": #{ "type": "boolean" },
        "hasHorizon": #{ "type": "boolean" },
        "missing": #{ "type": "string" },
        "reason": #{ "type": "string" },
    },
};

let label_schema = #{
    "type": "object",
    "required": ["ok"],
    "properties": #{ "ok": #{ "type": "boolean" } },
};

let bug_id = if args == () { () } else { args.bugId };
if bug_id == () || bug_id == "" {
    complete(#{ error: "args.bugId is required", bugId: (), action: "error", reason: "args.bugId is required" });
}

phase("Check");

// Step 1 — the deterministic half. The agent is a shell, not a judge.
let eval_cmd = "/opt/homebrew/bin/bash -c '\"$(git rev-parse --show-toplevel)/.claude/scripts/issue-compliance-eval.sh\" \"" + bug_id + "\"'";
let eval_p = "Run exactly this command:\n" + eval_cmd + "\n\n";
eval_p += "It prints one JSON object on stdout. Return that object unchanged. Do not decide ";
eval_p += "compliance yourself, do not re-read the bug, and do not repair or reinterpret any field.";

let e = agent(eval_p, #{
    label: "evaluate:" + bug_id,
    phase: "Check",
    capability_mode: "execute",
    output_schema: eval_schema,
});

if e == () || !e.success || e.output == () {
    complete(#{ bugId: bug_id, action: "error", reason: "could not read bug data" });
}

let state = e.output.state;
let reason = if e.output.reason != () { e.output.reason } else { "" };

if state == "error" {
    complete(#{ bugId: bug_id, action: "error", reason: reason });
}
if state == "already-flagged" {
    complete(#{ bugId: bug_id, action: "already-flagged", reason: reason });
}
if state == "already-ok" {
    complete(#{ bugId: bug_id, action: "already-ok", reason: reason });
}

// Step 2 — the only part that needs an agent: one label write under the store lock.
let label = if state == "compliant" { "compliance-ok" } else { "needs-actionability" };
let lock = "source \"$(git rev-parse --show-toplevel)/.claude/scripts/lib/gitbug-store-lock.sh\"";
let write_cmd = "/opt/homebrew/bin/bash -c '" + lock + " && with_gitbug_lock git bug bug label new \"" + bug_id + "\" " + label + "'";
let write_p = "Run this command and report the outcome:\n" + write_cmd + "\n\n";
write_p += "If it exits with code 0, return ok=true. If it fails, return ok=false. Do not retry.";

let w = agent(write_p, #{
    label: label + ":" + bug_id,
    phase: "Check",
    capability_mode: "execute",
    output_schema: label_schema,
});

let written = w != () && w.success && w.output != () && w.output.ok == true;
let action = if state == "compliant" { "compliant" } else { "flagged" };
complete(#{ bugId: bug_id, action: action, reason: reason, labelWritten: written });
