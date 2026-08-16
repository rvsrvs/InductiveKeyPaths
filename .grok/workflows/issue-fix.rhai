// GENERATED FROM issue-fix.workflow.yaml — DO NOT EDIT
// emitter: grok.sh 0.3.0   pack: plan-lifecycle   spec sha: 545f09e
let meta = #{
    name: "issue-fix",
    description: "Assess a single bug: close stale/not-applicable with rationale, or fix with tests + build verify + commit, then record the outcome. When NOT to use: invoke /plan-lifecycle:issue-review directly when you only need to inspect, annotate, or label a bug without attempting a fix.",
    whenToUse: "When asked to fix or close a specific git-bug entry by ID. Also called by issue-fix-sweep for each bug in a serial sweep.",
    phases: [
        #{ title: "Read", detail: "load the full bug record as JSON" },
        #{ title: "Assess", detail: "classify as close-stale, close-notapplicable, or fix" },
        #{ title: "Fix", detail: "implement minimal fix + write tests; build + run tests + commit" },
        #{ title: "Record", detail: "comment + close (fixed/dismissed) or comment only (failed, left open)" },
    ],
};

let bugId = if args == () { () } else { args.bugId };
if bugId == () {
    complete(#{ error: "args.bugId is required" });
}

let read_schema = #{
    "properties": #{
        "body": #{ "type": "string" },
        "comments": #{ "items": #{ "type": "string" }, "type": "array" },
        "id": #{ "type": "string" },
        "labels": #{ "items": #{ "type": "string" }, "type": "array" },
        "status": #{ "type": "string" },
        "title": #{ "type": "string" },
    },
    "required": ["id", "title", "status", "labels", "body", "comments"],
    "type": "object",
};

let assess_schema = #{
    "properties": #{
        "action": #{ "enum": ["close-stale", "close-notapplicable", "fix"], "type": "string" },
        "reason": #{ "type": "string" },
    },
    "required": ["action", "reason"],
    "type": "object",
};

let dismiss_schema = #{
    "properties": #{
        "attempts": #{ "type": "integer" },
        "closed": #{ "type": "boolean" },
        "commented": #{ "type": "boolean" },
        "id": #{ "type": "string" },
    },
    "required": ["id", "commented", "closed", "attempts"],
    "type": "object",
};

let implement_schema = #{
    "properties": #{
        "blocker": #{ "type": "string" },
        "filesChanged": #{ "items": #{ "type": "string" }, "type": "array" },
        "fixDescription": #{ "type": "string" },
        "implemented": #{ "type": "boolean" },
        "testDescription": #{ "type": "string" },
    },
    "required": ["implemented", "fixDescription"],
    "type": "object",
};

let verify_schema = #{
    "properties": #{
        "buildPassed": #{ "type": "boolean" },
        "commitSha": #{ "type": "string" },
        "committed": #{ "type": "boolean" },
        "failureDetail": #{ "type": "string" },
        "testsPassed": #{ "type": "boolean" },
    },
    "required": ["buildPassed", "testsPassed", "committed"],
    "type": "object",
};

let close_fixed_schema = #{
    "properties": #{
        "attempts": #{ "type": "integer" },
        "closed": #{ "type": "boolean" },
        "commented": #{ "type": "boolean" },
        "id": #{ "type": "string" },
    },
    "required": ["id", "commented", "closed", "attempts"],
    "type": "object",
};

phase("Read");

let read = agent("Run exactly this command:\n\n/opt/homebrew/bin/bash -c 'harness exec issue-review.sh --id " + bugId + " --json'\n\nIt prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.", #{
    label: "read",
    phase: "Read",
    capability_mode: "read",
    output_schema: read_schema,
});
if read == () || !read.success || read.output == () {
    complete(#{ action: "error", bugId: bugId, success: false, summary: "Could not read bug " + bugId });
}
if bugId == "" {
    complete(#{ action: "error", bugId: "", success: false, summary: "No bugId provided in args" });
}

log("Read: \"" + read.output.title + "\" (" + read.output.status + ") — labels: " + to_debug(read.output.labels));

phase("Assess");

let assess = agent("You are assessing a bug in the InductiveKeyPath Swift package — a library providing\ninductive key paths and case paths for type-safe, composable traversal of Swift types.\n\nBug " + bugId + ":\n  Title:  " + read.output.title + "\n  Status: " + read.output.status + "\n  Labels: " + to_debug(read.output.labels) + "\n  Body:\n" + read.output.body + "\n\nPrior comments:\n" + to_debug(read.output.comments) + "\n\nChoose exactly one action:\n\n  \"close-stale\"         — The referenced code, API, or condition no longer exists.\n                          The bug is obsolete or was already resolved but never closed.\n\n  \"close-notapplicable\" — A design decision renders it moot; it is a duplicate; it\n                          describes intentional behaviour; it is a feature request; or\n                          it is out of scope for this package.\n\n  \"fix\"                 — A real, reproducible defect whose root cause is identifiable\n                          in the current codebase and addressable without a new plan.\n\nReturn the chosen action and a clear one-paragraph reason.", #{
    label: "assess:" + bugId,
    phase: "Assess",
    capability_mode: "read",
    output_schema: assess_schema,
});
if assess == () || !assess.success || assess.output == () {
    complete(#{ action: "error", bugId: bugId, success: false, summary: "Assessment agent returned null" });
}
if assess.output.action != "fix" {
    phase("Record");

    let select_1 = if assess.output.action == "close-stale" { "Stale" } else { "Not applicable" };
    let dismiss = agent("Run exactly this command, feeding it the here-document that follows on standard input:\n\n/opt/homebrew/bin/bash -c 'harness exec issue-close.sh --id " + bugId + " --comment-stdin' <<'HARNESS_STDIN'\n" + select_1 + " — automated assessment (issue-fix): " + assess.output.reason + "\nHARNESS_STDIN\n\nIt prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.", #{
        label: "dismiss",
        phase: "Record",
        capability_mode: "write",
        output_schema: dismiss_schema,
    });
    if dismiss == () || !dismiss.success || dismiss.output == () {
        complete(#{
            action: "error",
            bugId: bugId,
            success: false,
            summary: "Could not comment or close bug " + bugId,
        });
    }
    if dismiss.output.closed {
        complete(#{ action: select_2, bugId: bugId, success: true, summary: assess.output.reason });
    }
    let select_2 = if assess.output.action == "close-stale" { "closed-stale" } else { "closed-notapplicable" };
    if !dismiss.output.closed {
        complete(#{
            action: "failed",
            bugId: bugId,
            success: false,
            summary: "The bug was commented but " + dismiss.output.attempts + " close attempt(s) did not take effect — left open for manual follow-up.",
        });
    }
}

phase("Fix");

let implement = agent("Implement a targeted fix for this bug in the InductiveKeyPath Swift package.\n\nBug " + bugId + ": " + read.output.title + "\nRoot cause (from assessment): " + assess.output.reason + "\nBody:\n" + read.output.body + "\n\nFollow these steps exactly:\n\n1. LOCATE — Use XcodeGrep and XcodeRead (or XcodeGlob) to find the file(s) responsible\n   for the defect. Read the relevant source and test files before making any changes.\n\n2. FIX — Apply the minimal targeted change to address the root cause. Do not refactor,\n   rename, or clean up unrelated code. Do not add features.\n\n3. TEST — Write a new @Test function (import Testing — use the Swift Testing framework)\n   that reproduces the bug on the unfixed code (note this in a comment) and passes\n   after the fix. Place it in the most appropriate existing test file.\n   If a unit test genuinely cannot be written (external state, pure build issue),\n   explain why in the \"blocker\" field but still set implemented=true.\n\nReturn:\n  implemented     — true if code edits were made; false if nothing could be changed\n  filesChanged    — paths of edited files (relative to repo root)\n  fixDescription  — what was changed and why it fixes the root cause (1-2 sentences)\n  testDescription — what the new test covers (1 sentence), or why one could not be written\n  blocker         — only when implemented=false: what prevented the fix", #{
    label: "implement:" + bugId,
    phase: "Fix",
    capability_mode: "write",
    output_schema: implement_schema,
});
if implement == () || !implement.success || implement.output == () {
    complete(#{
        action: "failed",
        bugId: bugId,
        success: false,
        summary: "Implementation agent returned no result",
    });
}
if !implement.output.implemented {
    phase("Record");

    let record_blocked = agent("Run exactly this command, feeding it the here-document that follows on standard input:\n\n/opt/homebrew/bin/bash -c 'harness exec issue-review.sh --id " + bugId + " --comment-stdin' <<'HARNESS_STDIN'\nAutomated fix attempt (issue-fix): implementation could not proceed. " + implement.output.blocker + " — left open for manual follow-up.\nHARNESS_STDIN\n\nReturn its output unchanged. Do not decide anything yourself and do not reinterpret it.", #{
        label: "record_blocked",
        phase: "Record",
        capability_mode: "write",
    });
    if true {
        complete(#{ action: "failed", bugId: bugId, success: false, summary: implement.output.blocker });
    }
}

phase("Fix");

log("Implement: changed " + to_debug(implement.output.filesChanged) + " — " + implement.output.fixDescription);

let verify = agent("Verify the fix for bug " + bugId + " and commit it if build and tests pass.\n\nChanged files: " + to_debug(implement.output.filesChanged) + "\nFix: " + implement.output.fixDescription + "\nTest: " + implement.output.testDescription + "\n\nSteps:\n\n1. BUILD — Run BuildProject via the Xcode MCP tool. Zero warnings required (project\n   treats warnings as errors). If it fails, collect ALL diagnostics, fix every issue\n   in one pass, then rebuild once. If still failing, set buildPassed=false.\n\n2. TEST — Run RunAllTests (or RunSomeTests for the affected suite). If tests fail,\n   fix them in one repair pass, then re-run once. If still failing, set testsPassed=false.\n\n3. COMMIT — Only if buildPassed=true AND testsPassed=true:\n   Use the Skill tool to invoke the \"vcs:git-commit\" skill.\n   Files to stage: " + to_debug(implement.output.filesChanged) + "\n   Title: fix(" + bugId + "): " + read.output.title + "\n   Body: " + implement.output.fixDescription + " " + implement.output.testDescription + "\n\nReturn: buildPassed, testsPassed, committed (true only if git-commit succeeded),\ncommitSha (if available), failureDetail (non-empty only on failure).", #{
    label: "verify:" + bugId,
    phase: "Fix",
    capability_mode: "write",
    output_schema: verify_schema,
});
if verify == () || !verify.success || verify.output == () {
    complete(#{ action: "failed", bugId: bugId, success: false, summary: "Verify agent returned no result" });
}
if verify.output.buildPassed && verify.output.testsPassed && verify.output.committed {
    phase("Record");

    let close_fixed = agent("Run exactly this command, feeding it the here-document that follows on standard input:\n\n/opt/homebrew/bin/bash -c 'harness exec issue-close.sh --id " + bugId + " --comment-stdin' <<'HARNESS_STDIN'\nFixed by automated issue-fix sweep. " + implement.output.fixDescription + " Test: " + implement.output.testDescription + " Commit: " + verify.output.commitSha + "\nHARNESS_STDIN\n\nIt prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.", #{
        label: "close_fixed",
        phase: "Record",
        capability_mode: "write",
        output_schema: close_fixed_schema,
    });
    if close_fixed == () || !close_fixed.success || close_fixed.output == () {
        complete(#{
            action: "fixed",
            bugId: bugId,
            success: true,
            summary: implement.output.fixDescription + " (the bug could not be closed — close it by hand)",
        });
    }
    if close_fixed.output.closed {
        complete(#{ action: "fixed", bugId: bugId, success: true, summary: implement.output.fixDescription });
    }
    if !close_fixed.output.closed {
        complete(#{
            action: "fixed",
            bugId: bugId,
            success: true,
            summary: implement.output.fixDescription + " — the fix landed but " + close_fixed.output.attempts + " close attempt(s) did not take effect; close the bug by hand.",
        });
    }
}

let select_3 = if verify.output.buildPassed { "Tests failed" } else { "Build failed" };
let select_4 = if verify.output.failureDetail != "" { verify.output.failureDetail } else { (select_3) };
let record_failed = agent("Run exactly this command, feeding it the here-document that follows on standard input:\n\n/opt/homebrew/bin/bash -c 'harness exec issue-review.sh --id " + bugId + " --comment-stdin' <<'HARNESS_STDIN'\nAutomated fix attempt (issue-fix): " + implement.output.fixDescription + " — blocked by: " + select_4 + ". Left open for manual follow-up.\nHARNESS_STDIN\n\nReturn its output unchanged. Do not decide anything yourself and do not reinterpret it.", #{
    label: "record_failed",
    phase: "Record",
    capability_mode: "write",
});

let select_5 = if verify.output.buildPassed { "Tests failed" } else { "Build failed" };
let select_6 = if verify.output.failureDetail != "" { verify.output.failureDetail } else { (select_5) };
complete(#{ action: "failed", bugId: bugId, success: false, summary: select_6 });
