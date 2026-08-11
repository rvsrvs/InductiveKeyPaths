// Mirror of .claude/workflows/issue-compliance-check.js — Grok Rhai port.
// Not yet implemented: see .claude/workflows/issue-compliance-check.js for the canonical implementation.
// Contract: .grok/workflows/README.md
let meta = #{
    name: "issue-compliance-check",
    description: "Check one open bug for actionability compliance (Owner: body line, Resolution: body line, horizon:* label). Writes needs-actionability if non-compliant, compliance-ok if compliant. Returns { bugId, action, reason }.",
    phases: [
        #{ title: "Check", detail: "read bug body + labels, evaluate three compliance fields, write appropriate label under store lock" },
    ],
};

complete(#{ status: "DISCOVER_ERROR", message: "issue-compliance-check Rhai mirror is not yet implemented; use the Claude JS harness." });
