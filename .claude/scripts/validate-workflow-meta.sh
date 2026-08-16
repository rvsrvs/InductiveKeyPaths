#!/usr/bin/env bash
# when: you want to structurally validate that every shipped .claude/workflows/*.js file
#   carries a well-formed export const meta block (name, description, phases) before
#   committing or running workflow-review; run after editing any workflow's meta.
# usage: validate-workflow-meta.sh <workflow.js> [<workflow.js> ...]
# approved: yes
# Re-exec under bash 5+ if PATH resolved an older bash (hooks/MCP can carry a stripped PATH).
if ((BASH_VERSINFO[0] < 5)); then
    # shellcheck disable=SC2016  # ${BASH_VERSINFO[0]} expands in the probed shell, not here.
    for _b in $(command -v -a bash 2>/dev/null) /opt/homebrew/bin/bash /usr/local/bin/bash; do
        [ -x "$_b" ] || continue
        _v=$("$_b" -c 'echo ${BASH_VERSINFO[0]}' 2>/dev/null) || continue
        [ "${_v:-0}" -ge 5 ] && exec "$_b" "$0" "$@"
    done
    echo "requires bash 5+ (found $BASH_VERSION; none on PATH or either Homebrew prefix)" >&2
    exit 78
fi
set -euo pipefail

if [[ $# -eq 0 ]]; then
    echo "usage: validate-workflow-meta.sh <workflow.js> [<workflow.js> ...]" >&2
    exit 1
fi

ERRORS=0

for JS_FILE in "$@"; do
    BASENAME="$(basename "$JS_FILE" .js)"

    # --- Step 1: extract the export const meta = { ... } block ---
    # Grab from the first line matching 'export const meta' through the first
    # line that is a bare '}' at column 0.
    META_BLOCK="$(awk '/^export const meta/,/^\}/' "$JS_FILE")"
    if [[ -z "$META_BLOCK" ]]; then
        echo "FAIL [$BASENAME]: could not find 'export const meta' block" >&2
        ERRORS=$((ERRORS + 1))
        continue
    fi

    # --- Step 2: run node -e with harness globals stubbed and the meta block,
    #     then JSON.stringify the meta object ---
    META_JSON="$(node -e "
// Stub all workflow harness globals so the meta block evaluates cleanly.
const agent = () => {};
const parallel = () => {};
const pipeline = () => {};
const budget = { total: 0, remaining: () => 0 };
const log = () => {};
const Workflow = () => {};
// Evaluate the extracted meta block.
${META_BLOCK}
// Output the meta object as JSON.
console.log(JSON.stringify(meta));
" 2>&1)" || {
        echo "FAIL [$BASENAME]: node evaluation of meta block failed: $META_JSON" >&2
        ERRORS=$((ERRORS + 1))
        continue
    }

    # --- Step 3: validate meta JSON fields via jq ---

    # 3a: name must be a non-empty string matching the file basename.
    META_NAME="$(printf '%s' "$META_JSON" | jq -r '.name // ""')"
    if [[ -z "$META_NAME" ]]; then
        echo "FAIL [$BASENAME]: meta.name is absent or empty" >&2
        ERRORS=$((ERRORS + 1))
        continue
    fi
    if [[ "$META_NAME" != "$BASENAME" ]]; then
        echo "FAIL [$BASENAME]: meta.name ('$META_NAME') does not match file basename ('$BASENAME')" >&2
        ERRORS=$((ERRORS + 1))
        continue
    fi

    # 3b: description must be a non-empty string.
    META_DESC="$(printf '%s' "$META_JSON" | jq -r '.description // ""')"
    if [[ -z "$META_DESC" ]]; then
        echo "FAIL [$BASENAME]: meta.description is absent or empty" >&2
        ERRORS=$((ERRORS + 1))
        continue
    fi

    # 3c: phases, if present, must be an array where every element has
    #     a non-empty title (string) and a non-empty detail (string).
    PHASES_TYPE="$(printf '%s' "$META_JSON" | jq -r 'if has("phases") then (.phases | type) else "absent" end')"
    if [[ "$PHASES_TYPE" == "absent" ]]; then
        echo "ok [$BASENAME]: meta.name='$META_NAME'; description present; phases absent (ok)"
        continue
    fi
    if [[ "$PHASES_TYPE" != "array" ]]; then
        echo "FAIL [$BASENAME]: meta.phases is not an array (found type: $PHASES_TYPE)" >&2
        ERRORS=$((ERRORS + 1))
        continue
    fi

    # Check each phase element for non-empty title and detail.
    PHASES_VALID="$(printf '%s' "$META_JSON" | jq -r '
    .phases | to_entries[] |
    if (.value.title | (type == "string" and length > 0) | not) then
      "fail:phase-\(.key)-missing-title"
    elif (.value.detail | (type == "string" and length > 0) | not) then
      "fail:phase-\(.key)-missing-detail"
    else
      "ok"
    end
  ' | grep -v '^ok$' | head -1 || true)"

    if [[ -n "$PHASES_VALID" ]]; then
        echo "FAIL [$BASENAME]: $PHASES_VALID" >&2
        ERRORS=$((ERRORS + 1))
        continue
    fi

    echo "ok [$BASENAME]: meta.name='$META_NAME'; description present; phases valid"
done

if [[ "$ERRORS" -gt 0 ]]; then
    echo "$ERRORS file(s) failed meta structural validation" >&2
    exit 1
fi
echo "All workflow meta blocks passed structural validation."
