// GENERATED FROM issue-compliance-check.workflow.yaml — DO NOT EDIT
// emitter: grok.sh 0.1.0   pack: plan-lifecycle   spec sha: 49d4657
let meta = #{
    name: "issue-compliance-check",
    description: "Check one open bug for actionability compliance (Owner: body line, Resolution: body line, horizon:* label). Writes needs-actionability if non-compliant, compliance-ok if compliant. Returns { bugId, action, reason }.",
    whenToUse: "Called per-bug by the issue-triage skill compliance sweep. Pass args.bugId (full or 7-char prefix).",
    phases: [
        #{ title: "Check", detail: "evaluate compliance deterministically via issue-compliance-eval.sh, then write the appropriate label under store lock" },
    ],
};

let bugId = if args == () { () } else { args.bugId };
if bugId == () {
    complete(#{ error: "args.bugId is required" });
}

let evaluate_schema = #{
    "properties": #{
        "bugId": #{ "type": "string" },
        "hasHorizon": #{ "type": "boolean" },
        "hasOwner": #{ "type": "boolean" },
        "hasResolution": #{ "type": "boolean" },
        "missing": #{ "type": "string" },
        "reason": #{ "type": "string" },
        "state": #{ "type": "string" },
    },
    "required": ["bugId", "state", "hasOwner", "hasResolution", "hasHorizon", "missing", "reason"],
    "type": "object",
};

let write_label_schema = #{ "properties": #{ "ok": #{ "type": "boolean" } }, "required": ["ok"], "type": "object" };

phase("Check");

let evaluate = agent("Run exactly this command:\n\n/opt/homebrew/bin/bash -c 'cd \"$(git rev-parse --show-toplevel)/.claude\" && scripts/issue-compliance-eval.sh \"" + bugId + "\"'\n\nIt prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.", #{
    label: "evaluate",
    phase: "Check",
    capability_mode: "read",
    output_schema: evaluate_schema,
});
if evaluate == () || !evaluate.success || evaluate.output == () {
    complete(#{ action: "error", bugId: bugId, reason: "could not read bug data" });
}
if evaluate.output.state == "error" {
    complete(#{ action: "error", bugId: bugId, reason: evaluate.output.reason });
}
if evaluate.output.state == "already-flagged" {
    complete(#{ action: "already-flagged", bugId: bugId, reason: evaluate.output.reason });
}
if evaluate.output.state == "already-ok" {
    complete(#{ action: "already-ok", bugId: bugId, reason: evaluate.output.reason });
}

let select_1 = if evaluate.output.state == "compliant" { "compliance-ok" } else { "needs-actionability" };
let write_label = agent("Run this command and report the outcome:\n/opt/homebrew/bin/bash -c 'source \"$(git rev-parse --show-toplevel)/.claude/scripts/lib/gitbug-store-lock.sh\" && with_gitbug_lock git bug bug label new \"" + bugId + "\" " + select_1 + "'\n\nIf it exits with code 0, return ok=true. If it fails, return ok=false. Do not retry.", #{
    label: select_1 + ":" + bugId,
    phase: "Check",
    capability_mode: "execute",
    output_schema: write_label_schema,
});

let select_2 = if evaluate.output.state == "compliant" { "compliant" } else { "flagged" };
complete(#{
    action: select_2,
    bugId: bugId,
    labelWritten: write_label.output.ok,
    reason: evaluate.output.reason,
});
