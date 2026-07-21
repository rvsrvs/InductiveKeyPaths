#!/usr/bin/env bash
# post-checkout hook: warns and reverts if a worktree switches away from its assigned branch.
# Args: $1=prev-HEAD $2=new-HEAD $3=1(branch-checkout)|0(file-checkout)

IS_BRANCH="$3"
[[ "$IS_BRANCH" != "1" ]] && exit 0

REPO=$(git rev-parse --show-toplevel)
CURRENT=$(git branch --show-current)

case "$(basename "$REPO")" in
    claude)  EXPECTED="wt/claude"  ;;
    wiki)    EXPECTED="wt/wiki"    ;;
    docc)    EXPECTED="wt/docc"    ;;
    vision)  EXPECTED="wt/vision"  ;;
    scratch) EXPECTED="wt/scratch" ;;
    *)       exit 0 ;;
esac

if [[ "$CURRENT" != "$EXPECTED" ]]; then
    echo "❌ .worktrees/$(basename "$REPO") is locked to '$EXPECTED' — reverting checkout." >&2
    git checkout "$EXPECTED" 2>/dev/null
    exit 1
fi
