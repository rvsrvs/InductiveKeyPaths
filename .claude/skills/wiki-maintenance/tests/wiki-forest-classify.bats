#!/usr/bin/env bats
# Pure classifier fixtures for wiki-forest-classify.sh (forest-ingest contracts).
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    SCRIPT="$(git rev-parse --show-toplevel)/.claude/skills/wiki-maintenance/scripts/wiki-forest-classify.sh"
}

@test "namespace TypeTheory → TypeTheory" {
    run "$BREW_BASH" "$SCRIPT" --namespace TypeTheory/Optics
    [ "$status" -eq 0 ]
    [ "$output" = "TypeTheory" ]
}

@test "namespace Tooling → Tooling" {
    run "$BREW_BASH" "$SCRIPT" --namespace Tooling/Skills
    [ "$status" -eq 0 ]
    [ "$output" = "Tooling" ]
}

@test "namespace People → Brain" {
    run "$BREW_BASH" "$SCRIPT" --namespace People/Some-Author
    [ "$status" -eq 0 ]
    [ "$output" = "Brain" ]
}

@test "namespace Optics without IKP keywords → TypeTheory" {
    run "$BREW_BASH" "$SCRIPT" --namespace Optics --text "profunctor optics survey"
    [ "$status" -eq 0 ]
    [ "$output" = "TypeTheory" ]
}

@test "namespace Optics with IKP keywords → IKP" {
    run "$BREW_BASH" "$SCRIPT" --namespace Optics --text "InductiveKeyPath design notes"
    [ "$status" -eq 0 ]
    [ "$output" = "IKP" ]
}

@test "Content default without keywords → TypeTheory" {
    run "$BREW_BASH" "$SCRIPT" --namespace Content --text "some paper abstract"
    [ "$status" -eq 0 ]
    [ "$output" = "TypeTheory" ]
}

@test "text DSPy / skill literature → Tooling" {
    run "$BREW_BASH" "$SCRIPT" --text "Khattab et al DSPy agent harness paper"
    [ "$status" -eq 0 ]
    [ "$output" = "Tooling" ]
}

@test "text inductive keypath impl → IKP" {
    run "$BREW_BASH" "$SCRIPT" --text "How #inductive expands in Sources/Inductive"
    [ "$status" -eq 0 ]
    [ "$output" = "IKP" ]
}

@test "text type theory / Yoneda → TypeTheory" {
    run "$BREW_BASH" "$SCRIPT" --text "Yoneda lemma and homotopy type theory notes"
    [ "$status" -eq 0 ]
    [ "$output" = "TypeTheory" ]
}

@test "text forest hub registry → Brain" {
    run "$BREW_BASH" "$SCRIPT" --text "wiki-forest registry owned by the forest hub"
    [ "$status" -eq 0 ]
    [ "$output" = "Brain" ]
}

@test "conflicting IKP + Tooling signals → REVIEW" {
    run "$BREW_BASH" "$SCRIPT" --text "InductiveKeyPath skill harness Claude Code workflow"
    [ "$status" -eq 0 ]
    [ "$output" = "REVIEW" ]
}

@test "explicit needs review → REVIEW" {
    run "$BREW_BASH" "$SCRIPT" --text "ambiguous paper needs review"
    [ "$status" -eq 0 ]
    [ "$output" = "REVIEW" ]
}

@test "empty inputs → REVIEW" {
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
    [ "$output" = "REVIEW" ]
}

@test "free text with no signals → REVIEW" {
    run "$BREW_BASH" "$SCRIPT" --text "miscellaneous notes about weather"
    [ "$status" -eq 0 ]
    [ "$output" = "REVIEW" ]
}
