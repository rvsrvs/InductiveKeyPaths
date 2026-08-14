// Mirror of .claude/workflows/issue-compliance-check.js — Grok Rhai port.
// Field evaluation + label write run in agents (no regex in Rhai).
// Contract: .grok/workflows/README.md
let meta = #{
    name: "issue-compliance-check",
    description: "Check one open bug for actionability compliance (Owner: body line, Resolution: body line, horizon:* label). Writes needs-actionability if non-compliant, compliance-ok if compliant. Returns { bugId, action, reason }.",
    phases: [
        #{ title: "Check", detail: "read bug body + labels, evaluate three compliance fields, write appropriate label under store lock" },
    ],
};

let result_schema = #{
    "type": "object",
    "required": ["action", "reason"],
    "properties": #{
        "action": #{ "type": "string" },
        "reason": #{ "type": "string" },
        "labelWritten": #{ "type": "boolean" },
    },
};

let bug_id = if args == () { () } else { args.bugId };
if bug_id == () || bug_id == "" {
    complete(#{ error: "args.bugId is required", bugId: (), action: "error", reason: "args.bugId is required" });
}

phase("Check");

let p = "";
p += "Check actionability compliance for git-bug id " + bug_id + ".\n";
p += "Use tools. Do not invent body or labels.\n\n";
p += "1. Read body and labels:\n";
p += "   git bug bug show --field body \"" + bug_id + "\" 2>/dev/null || echo \"\"\n";
p += "   git bug bug show --field labels \"" + bug_id + "\" 2>/dev/null || echo \"\"\n\n";
p += "2. If labels already include needs-actionability, return action=already-flagged,\n";
p += "   reason='already carries needs-actionability'. Do not write labels.\n";
p += "3. If labels already include compliance-ok, return action=already-ok,\n";
p += "   reason='already carries compliance-ok'. Do not write labels.\n";
p += "4. Compliant iff body has a line starting with Owner: AND a line starting with\n";
p += "   Resolution: AND labels include a horizon:<value> token (value non-empty).\n";
p += "5. If compliant, under store lock add label compliance-ok:\n";
p += "   source \"$(git rev-parse --show-toplevel)/.claude/scripts/lib/gitbug-store-lock.sh\"\n";
p += "   with_gitbug_lock git bug bug label new \"" + bug_id + "\" compliance-ok\n";
p += "   Return action=compliant, reason='Owner:true Resolution:true horizon:true',\n";
p += "   labelWritten=true on exit 0.\n";
p += "6. If non-compliant, add needs-actionability the same way.\n";
p += "   Return action=flagged, reason='missing: <Owner, Resolution, and/or horizon>',\n";
p += "   labelWritten=true on exit 0.\n";
p += "If the bug cannot be read, return action=error, reason='could not read bug data'.";

let r = agent(p, #{
    label: "check:" + bug_id,
    phase: "Check",
    capability_mode: "execute",
    output_schema: result_schema,
});

if r == () || !r.success || r.output == () {
    complete(#{ bugId: bug_id, action: "error", reason: "could not read bug data" });
}

let action_s = if r.output.action != () { r.output.action } else { "error" };
let reason_s = if r.output.reason != () { r.output.reason } else { "" };
let written = r.output.labelWritten == true;
complete(#{ bugId: bug_id, action: action_s, reason: reason_s, labelWritten: written });
