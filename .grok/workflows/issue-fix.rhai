// Mirror of .claude/workflows/issue-fix.js — Grok Rhai port.
// Sequential agents (no pipeline, no nested workflows).
// Build/test: swift build / swift test (no Xcode MCP). Commit via git-commit skill.
// Contract: .grok/workflows/README.md
let meta = #{
    name: "issue-fix",
    description: "Assess a single bug: close stale/not-applicable with rationale, or fix with tests + build verify + commit, then record the outcome. When NOT to use: invoke /plan-lifecycle:issue-review directly when you only need to inspect, annotate, or label a bug without attempting a fix.",
    phases: [
        #{ title: "Read", detail: "load full bug record via issue-review.sh --id" },
        #{ title: "Assess", detail: "classify as close-stale, close-notapplicable, or fix" },
        #{ title: "Fix", detail: "implement minimal fix + write tests; build + run tests + commit" },
        #{ title: "Record", detail: "comment + close (fixed/dismissed) or comment only (failed, left open)" },
    ],
};

let bug_detail_schema = #{
    "type": "object",
    "required": ["id", "title", "status"],
    "properties": #{
        "id": #{ "type": "string" },
        "title": #{ "type": "string" },
        "status": #{ "type": "string" },
        "labels": #{ "type": "string" },
        "body": #{ "type": "string" },
        "comments": #{ "type": "string" },
    },
};

let assess_schema = #{
    "type": "object",
    "required": ["action", "reason"],
    "properties": #{
        "action": #{ "type": "string", "enum": ["close-stale", "close-notapplicable", "fix"] },
        "reason": #{ "type": "string" },
    },
};

let impl_schema = #{
    "type": "object",
    "required": ["implemented", "fixDescription"],
    "properties": #{
        "implemented": #{ "type": "boolean" },
        "filesChanged": #{ "type": "array", "items": #{ "type": "string" } },
        "fixDescription": #{ "type": "string" },
        "testDescription": #{ "type": "string" },
        "blocker": #{ "type": "string" },
    },
};

let verify_schema = #{
    "type": "object",
    "required": ["buildPassed", "testsPassed", "committed"],
    "properties": #{
        "buildPassed": #{ "type": "boolean" },
        "testsPassed": #{ "type": "boolean" },
        "committed": #{ "type": "boolean" },
        "commitSha": #{ "type": "string" },
        "failureDetail": #{ "type": "string" },
    },
};

let closed_schema = #{
    "type": "object",
    "required": ["closed"],
    "properties": #{
        "closed": #{ "type": "boolean" },
    },
};

let bug_id = if args == () { () } else { args.bugId };
if bug_id == () || bug_id == "" {
    log("ERROR: args.bugId is required");
    complete(#{ bugId: (), action: "error", success: false, summary: "No bugId provided in args" });
}

// ─── Read ───────────────────────────────────────────────────────────────────
phase("Read");

let read_prompt = "";
read_prompt += "Run this exact command and parse its output into the schema.\n";
read_prompt += "Use tools. Do not invent a bug record.\n\n";
read_prompt += "/opt/homebrew/bin/bash \"$(git rev-parse --show-toplevel)/.claude/skills/issue-review/scripts/issue-review.sh\" --id ";
read_prompt += bug_id;
read_prompt += "\n\nReturn:\n";
read_prompt += "  id       — the bug ID string\n";
read_prompt += "  title    — the bug title\n";
read_prompt += "  status   — \"open\" or \"closed\"\n";
read_prompt += "  labels   — comma-separated label string (not an array)\n";
read_prompt += "  body     — the main description text\n";
read_prompt += "  comments — prior comments joined with newlines, or empty string\n\n";
read_prompt += "If the command fails or the bug is not found, return ";
read_prompt += "id='" + bug_id + "', title='(not found)', status='error', labels='', body='', comments=''.";

let read_r = agent(read_prompt, #{
    label: "read:" + bug_id,
    phase: "Read",
    capability_mode: "read-only",
    output_schema: bug_detail_schema,
});

if read_r == () || !read_r.success || read_r.output == () {
    log("ERROR: could not read bug " + bug_id);
    complete(#{ bugId: bug_id, action: "error", success: false, summary: "Could not read bug " + bug_id });
}

let detail = read_r.output;
let status_s = if detail.status != () { detail.status } else { "error" };
if status_s == "error" {
    log("ERROR: could not read bug " + bug_id);
    complete(#{ bugId: bug_id, action: "error", success: false, summary: "Could not read bug " + bug_id });
}

let title_s = if detail.title != () { detail.title } else { "(unknown)" };
let labels_s = if detail.labels != () { detail.labels } else { "none" };
if labels_s == "" { labels_s = "none"; }
let body_s = if detail.body != () { detail.body } else { "(no body)" };
let comments_s = if detail.comments != () { detail.comments } else { "" };
log("Read: \"" + title_s + "\" (" + status_s + ") — labels: " + labels_s);

// ─── Assess ─────────────────────────────────────────────────────────────────
phase("Assess");

let assess_prompt = "";
assess_prompt += "You are assessing a bug in the InductiveKeyPath Swift package.\n\n";
assess_prompt += "Bug " + bug_id + ":\n";
assess_prompt += "  Title:  " + title_s + "\n";
assess_prompt += "  Status: " + status_s + "\n";
assess_prompt += "  Labels: " + labels_s + "\n";
assess_prompt += "  Body:\n" + body_s + "\n";
if comments_s != "" {
    assess_prompt += "\nPrior comments:\n" + comments_s + "\n";
}
assess_prompt += "\nChoose exactly one action:\n\n";
assess_prompt += "  \"close-stale\"         — The referenced code, API, or condition no longer exists.\n";
assess_prompt += "                          The bug is obsolete or was already resolved but never closed.\n\n";
assess_prompt += "  \"close-notapplicable\" — A design decision renders it moot; it is a duplicate; it\n";
assess_prompt += "                          describes intentional behaviour; it is a feature request; or\n";
assess_prompt += "                          it is out of scope for this package.\n\n";
assess_prompt += "  \"fix\"                 — A real, reproducible defect whose root cause is identifiable\n";
assess_prompt += "                          in the current codebase and addressable without a new plan.\n\n";
assess_prompt += "Return the chosen action and a clear one-paragraph reason. Inspect the tree with tools before deciding.";

let assess_r = agent(assess_prompt, #{
    label: "assess:" + bug_id,
    phase: "Assess",
    capability_mode: "read-only",
    output_schema: assess_schema,
});

if assess_r == () || !assess_r.success || assess_r.output == () {
    log("ERROR: assessment returned null for " + bug_id);
    complete(#{ bugId: bug_id, action: "error", success: false, summary: "Assessment agent returned null" });
}

let assessment = assess_r.output;
let assess_action = if assessment.action != () { assessment.action } else { "" };
let assess_reason = if assessment.reason != () { assessment.reason } else { "" };
if assess_action == "" {
    complete(#{ bugId: bug_id, action: "error", success: false, summary: "Assessment missing action" });
}
log("Assess: " + assess_action + " — " + assess_reason);

// ─── Close path ─────────────────────────────────────────────────────────────
if assess_action == "close-stale" || assess_action == "close-notapplicable" {
    phase("Record");
    let close_label = if assess_action == "close-stale" { "Stale" } else { "Not applicable" };
    let comment_text = close_label + " — automated assessment (issue-fix): " + assess_reason;

    let close_prompt = "";
    close_prompt += "Run these two commands in sequence. Separate --comment and --close.\n";
    close_prompt += "Use brew bash 5. Do not invent a different closer.\n\n";
    close_prompt += "Step 1 — add a comment (pass the comment as a single argument; strip any double quotes from it first):\n";
    close_prompt += "/opt/homebrew/bin/bash \"$(git rev-parse --show-toplevel)/.claude/skills/issue-review/scripts/issue-review.sh\" --id ";
    close_prompt += bug_id;
    close_prompt += " --comment <COMMENT>\n";
    close_prompt += "COMMENT text:\n";
    close_prompt += comment_text;
    close_prompt += "\n\nStep 2 — close the bug:\n";
    close_prompt += "/opt/homebrew/bin/bash \"$(git rev-parse --show-toplevel)/.claude/skills/issue-review/scripts/issue-review.sh\" --id ";
    close_prompt += bug_id;
    close_prompt += " --close\n";
    close_prompt += "Wait for each to succeed. Report any error output.";

    agent(close_prompt, #{
        label: "close:" + bug_id,
        phase: "Record",
        capability_mode: "execute",
    });

    let verify_close_prompt = "";
    verify_close_prompt += "Verify that bug " + bug_id + " is now closed. Run:\n\n";
    verify_close_prompt += "/opt/homebrew/bin/bash \"$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh\" --kind bug --status closed 2>/dev/null | grep -c \"^";
    verify_close_prompt += bug_id;
    verify_close_prompt += "\" || echo \"0\"\n\n";
    verify_close_prompt += "Return { closed: true } if the output is \"1\", { closed: false } if the output is \"0\".\n";
    verify_close_prompt += "If the enumerate script fails, return { closed: false }.";

    let close_v = agent(verify_close_prompt, #{
        label: "verify-close:" + bug_id,
        phase: "Record",
        capability_mode: "read-only",
        output_schema: closed_schema,
    });

    let is_closed = close_v != () && close_v.success && close_v.output != () && close_v.output.closed == true;
    if !is_closed {
        log("WARNING: --close did not take effect for " + bug_id + " — retrying once");
        let retry_p = "";
        retry_p += "The previous --close command did not take effect. Run it again:\n\n";
        retry_p += "/opt/homebrew/bin/bash \"$(git rev-parse --show-toplevel)/.claude/skills/issue-review/scripts/issue-review.sh\" --id ";
        retry_p += bug_id;
        retry_p += " --close\n\nReport any error output.";
        agent(retry_p, #{
            label: "retry-close:" + bug_id,
            phase: "Record",
            capability_mode: "execute",
        });
    }

    let done_action = if assess_action == "close-stale" { "closed-stale" } else { "closed-notapplicable" };
    log("Closed " + bug_id + " as " + done_action);
    complete(#{ bugId: bug_id, action: done_action, success: true, summary: assess_reason });
}

if assess_action != "fix" {
    complete(#{ bugId: bug_id, action: "error", success: false, summary: "Unknown assessment action: " + assess_action });
}

// ─── Fix — implement ────────────────────────────────────────────────────────
phase("Fix");

let impl_prompt = "";
impl_prompt += "Implement a targeted fix for this bug in the InductiveKeyPath package.\n\n";
impl_prompt += "Bug " + bug_id + ": " + title_s + "\n";
impl_prompt += "Root cause (from assessment): " + assess_reason + "\n";
impl_prompt += "Body: " + body_s + "\n\n";
impl_prompt += "Follow these steps exactly:\n\n";
impl_prompt += "1. LOCATE — Use grep and read_file to find the file(s) responsible.\n";
impl_prompt += "   Read the relevant source and test files before making any changes.\n\n";
impl_prompt += "2. FIX — Apply the minimal targeted change. Do not refactor, rename,\n";
impl_prompt += "   or clean up unrelated code. Do not add features.\n\n";
impl_prompt += "3. TEST — Add a regression test in the existing suite (bats for shell,\n";
impl_prompt += "   Swift Testing @Test for Swift). If a unit test cannot be written,\n";
impl_prompt += "   explain why in blocker but still set implemented=true when code changed.\n\n";
impl_prompt += "Return implemented, filesChanged, fixDescription, testDescription, blocker.";

let impl_r = agent(impl_prompt, #{
    label: "implement:" + bug_id,
    phase: "Fix",
    capability_mode: "all",
    output_schema: impl_schema,
});

let impl_ok = impl_r != () && impl_r.success && impl_r.output != () && impl_r.output.implemented == true;
if !impl_ok {
    let blocker = "Implementation agent returned null or made no changes";
    if impl_r != () && impl_r.success && impl_r.output != () && impl_r.output.blocker != () {
        blocker = impl_r.output.blocker;
    }
    log("Fix blocked for " + bug_id + ": " + blocker);
    phase("Record");
    let fail_p = "";
    fail_p += "Add a comment to bug " + bug_id + " explaining the failed attempt. Do NOT close it.\n\n";
    fail_p += "/opt/homebrew/bin/bash \"$(git rev-parse --show-toplevel)/.claude/skills/issue-review/scripts/issue-review.sh\" --id ";
    fail_p += bug_id;
    fail_p += " --comment <COMMENT>\n";
    fail_p += "COMMENT: Automated fix attempt (issue-fix): implementation could not proceed. ";
    fail_p += blocker;
    fail_p += " — left open for manual follow-up.";
    agent(fail_p, #{
        label: "comment-impl-failed:" + bug_id,
        phase: "Record",
        capability_mode: "execute",
    });
    complete(#{ bugId: bug_id, action: "failed", success: false, summary: blocker });
}

let impl = impl_r.output;
let fix_desc = if impl.fixDescription != () { impl.fixDescription } else { "" };
let test_desc = if impl.testDescription != () { impl.testDescription } else { "" };
log("Implement: " + fix_desc);

// ─── Fix — verify + commit ──────────────────────────────────────────────────
let verify_prompt = "";
verify_prompt += "Verify the fix for bug " + bug_id + " and commit it if build and tests pass.\n\n";
verify_prompt += "Fix: " + fix_desc + "\n";
verify_prompt += "Test: " + test_desc + "\n\n";
verify_prompt += "Steps:\n\n";
verify_prompt += "1. BUILD — run `swift build` from the repo root (Grok has no Xcode MCP).\n";
verify_prompt += "   Zero warnings required. If it fails, fix once and rebuild once.\n";
verify_prompt += "   If still failing, set buildPassed=false.\n\n";
verify_prompt += "2. TEST — run the affected suite (bats or `swift test --filter …`).\n";
verify_prompt += "   If tests fail, fix once and re-run once. If still failing, set testsPassed=false.\n\n";
verify_prompt += "3. COMMIT — only if buildPassed=true AND testsPassed=true:\n";
verify_prompt += "   Follow .claude/skills/git-commit/SKILL.md. Brew bash 5 only.\n";
verify_prompt += "   Title: fix(" + bug_id + "): " + title_s + "\n";
verify_prompt += "   Body: " + fix_desc + " " + test_desc + "\n";
verify_prompt += "   Stage only files you changed for this bug.\n\n";
verify_prompt += "Return buildPassed, testsPassed, committed, commitSha, failureDetail.";

let verify_r = agent(verify_prompt, #{
    label: "verify:" + bug_id,
    phase: "Fix",
    capability_mode: "all",
    output_schema: verify_schema,
});

phase("Record");

let v = if verify_r != () && verify_r.success && verify_r.output != () { verify_r.output } else { () };
let fix_succeeded = v != () && v.buildPassed == true && v.testsPassed == true && v.committed == true;

if fix_succeeded {
    let sha = if v.commitSha != () { v.commitSha } else { "" };
    let success_comment = "Fixed by automated issue-fix sweep. " + fix_desc;
    if test_desc != "" { success_comment += " Test: " + test_desc; }
    if sha != "" { success_comment += " Commit: " + sha; }

    let ok_p = "";
    ok_p += "Run these two commands in sequence (one-mutation-per-call):\n\n";
    ok_p += "Step 1 — comment:\n";
    ok_p += "/opt/homebrew/bin/bash \"$(git rev-parse --show-toplevel)/.claude/skills/issue-review/scripts/issue-review.sh\" --id ";
    ok_p += bug_id;
    ok_p += " --comment <COMMENT>\nCOMMENT: ";
    ok_p += success_comment;
    ok_p += "\n\nStep 2 — close:\n";
    ok_p += "/opt/homebrew/bin/bash \"$(git rev-parse --show-toplevel)/.claude/skills/issue-review/scripts/issue-review.sh\" --id ";
    ok_p += bug_id;
    ok_p += " --close\nWait for each to succeed.";

    agent(ok_p, #{
        label: "close-fixed:" + bug_id,
        phase: "Record",
        capability_mode: "execute",
    });

    let v2p = "";
    v2p += "Verify that bug " + bug_id + " is now closed. Run:\n\n";
    v2p += "/opt/homebrew/bin/bash \"$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh\" --kind bug --status closed 2>/dev/null | grep -c \"^";
    v2p += bug_id;
    v2p += "\" || echo \"0\"\n\n";
    v2p += "Return { closed: true } if the output is \"1\", else { closed: false }.";

    let close_v2 = agent(v2p, #{
        label: "verify-close:" + bug_id,
        phase: "Record",
        capability_mode: "read-only",
        output_schema: closed_schema,
    });
    let closed2 = close_v2 != () && close_v2.success && close_v2.output != () && close_v2.output.closed == true;
    if !closed2 {
        log("WARNING: --close did not take effect for " + bug_id + " — retrying once");
        let rp = "/opt/homebrew/bin/bash \"$(git rev-parse --show-toplevel)/.claude/skills/issue-review/scripts/issue-review.sh\" --id " + bug_id + " --close";
        agent(rp, #{
            label: "retry-close:" + bug_id,
            phase: "Record",
            capability_mode: "execute",
        });
    }

    log("Fixed and closed " + bug_id);
    complete(#{ bugId: bug_id, action: "fixed", success: true, summary: fix_desc });
}

let failure_detail = "Verify agent returned null";
if v != () {
    if v.failureDetail != () && v.failureDetail != "" {
        failure_detail = v.failureDetail;
    } else if v.buildPassed != true {
        failure_detail = "Build failed";
    } else {
        failure_detail = "Tests failed";
    }
}

let fail_c = "";
fail_c += "Add a comment to bug " + bug_id + " documenting the failed fix. Do NOT close it.\n\n";
fail_c += "/opt/homebrew/bin/bash \"$(git rev-parse --show-toplevel)/.claude/skills/issue-review/scripts/issue-review.sh\" --id ";
fail_c += bug_id;
fail_c += " --comment <COMMENT>\n";
fail_c += "COMMENT: Automated fix attempt (issue-fix): " + fix_desc;
fail_c += " — blocked by: " + failure_detail + ". Left open for manual follow-up.";

agent(fail_c, #{
    label: "comment-verify-failed:" + bug_id,
    phase: "Record",
    capability_mode: "execute",
});

log("Fix failed for " + bug_id + ": " + failure_detail);
complete(#{ bugId: bug_id, action: "failed", success: false, summary: failure_detail });
